// Guided cooking journey (F5): prep checklist → one step per screen with
// media, timers, voice read-out and voice commands → rate, save and log.

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/genie_service.dart';
import '../../services/voice_service.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import 'ask_genie_sheet.dart';
import 'finish_page.dart';

class StepTimer {
  StepTimer(this.total) : remaining = total;
  final int total;
  int remaining;
  bool running = false;
  bool done = false;

  double get progress => total == 0 ? 0 : 1 - remaining / total;
}

class CookingScreen extends StatefulWidget {
  const CookingScreen({super.key, required this.recipe});
  final Recipe recipe;

  @override
  State<CookingScreen> createState() => _CookingScreenState();
}

class _CookingScreenState extends State<CookingScreen> with WidgetsBindingObserver {
  final _pages = PageController();
  int _page = 0; // 0 = prep, 1..n = steps, n+1 = finish
  late final Map<int, StepTimer> _timers = {
    for (var i = 0; i < widget.recipe.steps.length; i++)
      if (widget.recipe.steps[i].hasTimer) i: StepTimer(widget.recipe.steps[i].durationSec),
  };
  Timer? _ticker;
  final _prepChecked = <int>{};

  late final AppState _app = context.appRead;
  late final VoiceService _voice = _app.voice;
  late bool _readAloud = _app.readAloud;
  bool _listening = false;
  String _heard = '';
  String? _answer;
  int _rapidFailures = 0;
  DateTime _lastListenStart = DateTime.now();
  CookingChat? _chat;
  final List<ChatLine> _chatLog = [];

  final _startedAt = DateTime.now();
  final _stopwatch = Stopwatch()..start();
  late final List<int> _stepSeconds = List.filled(widget.recipe.steps.length, 0);

  Recipe get r => widget.recipe;
  int get _stepCount => r.steps.length;
  int? get _stepIndex => _page >= 1 && _page <= _stepCount ? _page - 1 : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_app.keepAwake) WakelockPlus.enable();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (_app.voiceCommands) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _setListening(true, announce: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    WakelockPlus.disable();
    _voice.stopListening();
    _voice.stopSpeaking();
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _voice.stopListening();
    } else if (state == AppLifecycleState.resumed && _listening) {
      _listen();
    }
  }

  // ───────────────────────────── Timers (F5.2) ─────────────────────────────

  void _tick() {
    var changed = false;
    _timers.forEach((i, t) {
      if (!t.running) return;
      changed = true;
      t.remaining--;
      if (t.remaining <= 0) {
        t
          ..remaining = 0
          ..running = false
          ..done = true;
        _timerDone(i);
      }
    });
    if (changed && mounted) setState(() {});
  }

  Future<void> _timerDone(int i) async {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.heavyImpact();
    Future.delayed(const Duration(milliseconds: 300), HapticFeedback.heavyImpact);
    Future.delayed(const Duration(milliseconds: 600), HapticFeedback.heavyImpact);
    if (!mounted) return;
    showToast(context, 'Step ${i + 1} timer is done', icon: CupertinoIcons.alarm_fill, color: Brand.orange);
    await _say('Step ${i + 1} timer is done.');
  }

  void _toggleTimer(int i) {
    final t = _timers[i]!;
    HapticFeedback.mediumImpact();
    setState(() {
      if (t.done) {
        t
          ..remaining = t.total
          ..done = false
          ..running = true;
      } else {
        t.running = !t.running;
      }
    });
  }

  void _resetTimer(int i) => setState(() {
        final t = _timers[i]!;
        t
          ..remaining = t.total
          ..running = false
          ..done = false;
      });

  void _addMinute(int i) => setState(() {
        final t = _timers[i]!;
        t
          ..remaining += 60
          ..done = false;
      });

  // ───────────────────────────── Navigation ─────────────────────────────

  void _goTo(int page) {
    if (page < 0 || page > _stepCount + 1) return;
    _pages.animateToPage(page, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  void _onPage(int page) {
    final prev = _stepIndex;
    if (prev != null) _stepSeconds[prev] += _stopwatch.elapsed.inSeconds;
    _stopwatch.reset();
    HapticFeedback.selectionClick();
    setState(() {
      _page = page;
      _answer = null;
    });
    final s = _stepIndex;
    if (s != null) {
      _readStep(s);
    } else if (page == _stepCount + 1) {
      _say('All done! Enjoy your ${r.title}. Make sure everything is cooked through before serving.');
    }
  }

  void _readStep(int s) {
    if (!_readAloud) return;
    final step = r.steps[s];
    final timer = step.hasTimer ? ' This step takes about ${_spokenDuration(step.durationSec)}. Say "start timer" when you\'re ready.' : '';
    _say('Step ${s + 1}. ${step.instruction}$timer');
  }

  String _spokenDuration(int sec) {
    if (sec < 60) return '$sec seconds';
    final m = (sec / 60).round();
    return m == 1 ? 'a minute' : '$m minutes';
  }

  // ───────────────────────────── Voice (F5.3) ─────────────────────────────

  Future<void> _say(String text) async {
    if (!_readAloud) return;
    await _voice.speak(text);
    if (mounted && _listening) _listen();
  }

  Future<void> _setListening(bool on, {bool announce = true}) async {
    if (on) {
      final ok = await _voice.ensureListeningAvailable();
      if (!mounted) return;
      if (!ok) {
        showToast(context, 'Allow the microphone to use voice commands', icon: CupertinoIcons.mic_slash_fill, color: Palette.of(context).red);
        return;
      }
      setState(() => _listening = true);
      if (announce) HapticFeedback.mediumImpact();
      _listen();
    } else {
      setState(() {
        _listening = false;
        _heard = '';
      });
      await _voice.stopListening();
    }
  }

  void _listen() {
    if (!_listening || !mounted || _voice.speaking.value) return;
    final now = DateTime.now();
    if (now.difference(_lastListenStart) < const Duration(seconds: 2)) {
      _rapidFailures++;
      if (_rapidFailures > 6) {
        _setListening(false);
        showToast(context, 'Voice commands paused — tap the mic to resume', icon: CupertinoIcons.mic_slash);
        return;
      }
    } else {
      _rapidFailures = 0;
    }
    _lastListenStart = now;
    _voice.listen(
      commands: true,
      listenFor: const Duration(seconds: 45),
      pauseFor: const Duration(seconds: 3),
      onWords: (w, isFinal) {
        if (!mounted) return;
        setState(() => _heard = w);
        if (isFinal && w.trim().isNotEmpty) _handle(w);
      },
      onDone: () {
        if (mounted && _listening && !_voice.speaking.value) {
          Future.delayed(const Duration(milliseconds: 350), _listen);
        }
      },
    );
  }

  Future<void> _handle(String words) async {
    final cmd = parseVoiceCommand(words);
    final s = _stepIndex;
    setState(() => _heard = '');
    switch (cmd) {
      case VoiceCommand.next:
        _goTo(_page + 1);
      case VoiceCommand.back:
        _goTo(_page - 1);
      case VoiceCommand.repeat:
        if (s != null) _readStep(s);
      case VoiceCommand.startTimer:
        if (s != null && _timers[s] != null && !_timers[s]!.running) _toggleTimer(s);
        if (s != null && _timers[s] != null) await _say('Timer started.');
      case VoiceCommand.pauseTimer:
        if (s != null && _timers[s]?.running == true) _toggleTimer(s);
      case VoiceCommand.ingredients:
        await _say('You need: ${r.ingredients.map((i) => '${i.amountLabel} ${i.ingredient.name}').join(', ')}.');
      case VoiceCommand.finish:
        _goTo(_stepCount + 1);
      case VoiceCommand.question:
        await _askQuick(words);
    }
  }

  // ───────────────────────────── Ask Genie (F5.4) ─────────────────────────────

  CookingChat get chat => _chat ??= _app.genie.startCookingChat(r, _app.profile);

  Future<String> _ask(String q) async {
    final s = _stepIndex;
    _chatLog.add(ChatLine(q, fromUser: true));
    try {
      final a = await chat.ask(q, stepIndex: s ?? -1, stepText: s != null ? r.steps[s].instruction : '');
      _chatLog.add(ChatLine(a, fromUser: false));
      return a;
    } on GenieException catch (e) {
      final msg = e.message;
      _chatLog.add(ChatLine(msg, fromUser: false, isError: true));
      return msg;
    }
  }

  Future<void> _askQuick(String q) async {
    setState(() => _answer = '…');
    final a = await _ask(q);
    if (!mounted) return;
    setState(() => _answer = a);
    await _say(a);
  }

  Future<void> _openAsk() async {
    final wasListening = _listening;
    if (wasListening) await _voice.stopListening();
    if (!mounted) return;
    await showCupertinoSheet<void>(
      context: context,
      scrollableBuilder: (ctx, controller) => AskGenieSheet(
        scrollController: controller,
        log: _chatLog,
        stepLabel: _stepIndex != null ? 'Step ${_stepIndex! + 1}' : r.title,
        onAsk: (q) async {
          final a = await _ask(q);
          if (_readAloud) unawaited(_voice.speak(a));
          return a;
        },
        voice: _voice,
      ),
    );
    if (mounted && wasListening) _listen();
  }

  // ───────────────────────────── Exit / finish ─────────────────────────────

  Future<void> _close() async {
    if (_page == 0 || _page == _stepCount + 1) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await confirm(
      context,
      title: 'Stop cooking?',
      message: 'Your timers will stop. You can start again from the recipe card.',
      action: 'Stop',
      destructive: true,
      cancel: 'Keep cooking',
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  Future<void> _finish({required int rating, required bool save, required bool log}) async {
    final s = _stepIndex;
    if (s != null) _stepSeconds[s] += _stopwatch.elapsed.inSeconds;
    try {
      await _app.finishCooking(r, rating: rating, save: save, log: log, startedAt: _startedAt, stepSeconds: _stepSeconds);
    } catch (_) {
      // Firestore queues writes offline; any other failure shouldn't block the user.
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    showToast(
      context,
      log ? 'Logged ${r.nutrition.calories} kcal · Bon appétit!' : 'Bon appétit!',
      icon: CupertinoIcons.checkmark_seal_fill,
    );
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Cooking mode is always dark: easier on the eyes in a kitchen, and the
    // focus stays on the step.
    return CupertinoTheme(
      data: buildTheme(Brightness.dark),
      child: Builder(builder: (context) {
        final p = Palette.of(context);
        final running = _timers.entries.where((e) => e.value.running && e.key != _stepIndex).toList();
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _close();
          },
          child: CupertinoPageScaffold(
            backgroundColor: const Color(0xFF000000),
            child: DefaultTextStyle(
              style: T.body.copyWith(color: p.label),
              child: Stack(
                children: [
                  const Positioned.fill(child: AmbientBackground(intensity: 0.55)),
                  SafeArea(
                    child: Column(
                      children: [
                        _topBar(p),
                        if (running.isNotEmpty) _runningTimers(p, running),
                        Expanded(
                          child: PageView(
                            controller: _pages,
                            onPageChanged: _onPage,
                            children: [
                              _prepPage(p),
                              for (var i = 0; i < _stepCount; i++) _stepPage(p, i),
                              FinishPage(recipe: r, canLog: _app.healthConsent, onFinish: _finish),
                            ],
                          ),
                        ),
                        if (_page <= _stepCount) _bottomBar(p),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _topBar(Palette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Column(
        children: [
          Row(
            children: [
              GlassIconButton(icon: CupertinoIcons.xmark, semanticLabel: 'Close', onTap: _close),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      _page == 0
                          ? 'Get ready'
                          : _page > _stepCount
                              ? 'Finished'
                              : 'Step $_page of $_stepCount',
                      style: T.headline,
                    ),
                    Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(color: p.secondary)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              GlassIconButton(
                icon: _readAloud ? CupertinoIcons.speaker_2_fill : CupertinoIcons.speaker_slash_fill,
                iconColor: _readAloud ? Brand.orange : p.secondary,
                semanticLabel: _readAloud ? 'Mute read-out' : 'Read steps aloud',
                onTap: () {
                  setState(() => _readAloud = !_readAloud);
                  if (!_readAloud) {
                    _voice.stopSpeaking();
                  } else if (_stepIndex != null) {
                    _readStep(_stepIndex!);
                  }
                },
              ),
              const SizedBox(width: 8),
              GlassIconButton(
                icon: _listening ? CupertinoIcons.mic_fill : CupertinoIcons.mic_slash_fill,
                iconColor: _listening ? CupertinoColors.white : p.secondary,
                tint: _listening ? Brand.pink.withValues(alpha: 0.85) : null,
                semanticLabel: _listening ? 'Turn off voice commands' : 'Turn on voice commands',
                onTap: () => _setListening(!_listening),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < _stepCount; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: p.fillStrong),
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 350),
                      alignment: Alignment.centerLeft,
                      widthFactor: i < _page - 1 || _page > _stepCount ? 1 : (i == _page - 1 ? 0.5 : 0),
                      child: Container(decoration: BoxDecoration(gradient: Brand.genie, borderRadius: BorderRadius.circular(2))),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _listening
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ValueListenableBuilder<double>(
                          valueListenable: _voice.soundLevel,
                          builder: (_, l, _) => AnimatedContainer(
                            duration: const Duration(milliseconds: 100),
                            width: 8 + (l.clamp(0, 10)) * 0.8,
                            height: 8 + (l.clamp(0, 10)) * 0.8,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Brand.pink),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _heard.isEmpty ? 'Say "next", "repeat", "start timer" or ask a question' : '"$_heard"',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.footnote.copyWith(color: _heard.isEmpty ? p.secondary : p.label),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _runningTimers(Palette p, List<MapEntry<int, StepTimer>> running) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final e in running)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Pressable(
                onTap: () => _goTo(e.key + 1),
                child: Glass(
                  radius: 100,
                  shadow: false,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    const Icon(CupertinoIcons.timer, size: 14, color: Brand.orange),
                    const SizedBox(width: 6),
                    Text('Step ${e.key + 1} · ${formatClock(e.value.remaining)}', style: T.footnoteBold),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _prepPage(Palette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 24),
      children: [
        Text('Before you start', style: T.title1),
        const SizedBox(height: 6),
        Text('Get everything out — it makes cooking calm and quick.', style: T.callout.copyWith(color: p.secondary)),
        const SizedBox(height: 20),
        Glass(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < r.ingredients.length; i++)
                Pressable(
                  scale: 0.99,
                  onTap: () => setState(() => _prepChecked.contains(i) ? _prepChecked.remove(i) : _prepChecked.add(i)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: _prepChecked.contains(i) ? Brand.genie : null,
                            border: _prepChecked.contains(i) ? null : Border.all(color: p.fillStrong, width: 2),
                          ),
                          child: _prepChecked.contains(i)
                              ? const Icon(CupertinoIcons.checkmark, size: 14, color: CupertinoColors.white)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            r.ingredients[i].ingredient.name,
                            style: T.body.copyWith(color: _prepChecked.contains(i) ? p.secondary : p.label),
                          ),
                        ),
                        Text(r.ingredients[i].amountLabel, style: T.subheadBold.copyWith(color: p.secondary)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (r.tools.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('Tools', style: T.headline),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final t in r.tools) Pill(label: t, icon: CupertinoIcons.wrench)]),
        ],
        const SizedBox(height: 22),
        Glass(
          radius: 18,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(CupertinoIcons.mic_circle_fill, color: Brand.orange, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Hands busy? Turn on the mic and say "next", "back", "repeat", "start timer" — or ask anything.',
                  style: T.subhead.copyWith(color: p.secondary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepPage(Palette p, int i) {
    final step = r.steps[i];
    final timer = _timers[i];
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.page, 4, Insets.page, 24),
      children: [
        // Step media (F5.1): dish image with a slow Ken Burns move, plus a
        // link to this moment in the original video where available.
        ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _KenBurns(seed: i, child: step.imageUrl != null
                    ? DishImage(url: step.imageUrl, emoji: r.emoji, seed: r.title)
                    : RecipeImage(recipe: r, emojiSize: 80)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x99000000)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 14,
                  child: Glass(
                    radius: 100,
                    shadow: false,
                    tint: const Color(0x66000000),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(children: [
                      Icon(step.icon, size: 15, color: CupertinoColors.white),
                      const SizedBox(width: 6),
                      Text('Step ${i + 1}', style: T.footnoteBold.copyWith(color: CupertinoColors.white)),
                    ]),
                  ),
                ),
                if (step.videoTimestampSec != null && r.source.url != null)
                  Positioned(
                    right: 14,
                    bottom: 14,
                    child: Pressable(
                      onTap: () => launchUrl(
                        Uri.parse('${r.source.url}&t=${step.videoTimestampSec}s'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: Glass(
                        radius: 100,
                        shadow: false,
                        tint: const Color(0x66000000),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        child: Row(children: [
                          const Icon(CupertinoIcons.play_fill, size: 13, color: CupertinoColors.white),
                          const SizedBox(width: 6),
                          Text('Watch this step', style: T.footnoteBold.copyWith(color: CupertinoColors.white)),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(step.instruction, style: T.title2.copyWith(fontWeight: FontWeight.w600, fontSize: 25, height: 1.3)),
        if (step.tip != null) ...[
          const SizedBox(height: 16),
          Glass(
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(CupertinoIcons.lightbulb_fill, color: Brand.orange, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(step.tip!, style: T.subhead.copyWith(color: p.secondary))),
              ],
            ),
          ),
        ],
        if (_answer != null && _stepIndex == i) ...[
          const SizedBox(height: 14),
          Glass(
            radius: 18,
            tint: Brand.violet.withValues(alpha: 0.22),
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(CupertinoIcons.sparkles, color: CupertinoColors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: _answer == '…'
                      ? const Align(alignment: Alignment.centerLeft, child: CupertinoActivityIndicator())
                      : Text(_answer!, style: T.subhead),
                ),
                GestureDetector(
                  onTap: () => setState(() => _answer = null),
                  child: Icon(CupertinoIcons.xmark_circle_fill, size: 20, color: p.tertiary),
                ),
              ],
            ),
          ),
        ],
        if (timer != null) ...[
          const SizedBox(height: 22),
          _timerCard(p, i, timer),
        ],
      ],
    );
  }

  Widget _timerCard(Palette p, int i, StepTimer t) {
    return Glass(
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Ring(
            progress: t.progress,
            size: 132,
            stroke: 9,
            gradient: t.done ? const LinearGradient(colors: [Brand.mint, Brand.mint]) : Brand.genie,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(formatClock(t.remaining), style: T.title1.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                Text(
                  t.done ? 'Done' : t.running ? 'Running' : 'Ready',
                  style: T.caption.copyWith(color: t.done ? Brand.mint : p.secondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                GenieButton(
                  label: t.done ? 'Restart' : t.running ? 'Pause' : 'Start timer',
                  icon: t.running ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                  height: 50,
                  onTap: () => _toggleTimer(i),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: SoftButton(label: '+1 min', height: 42, onTap: () => _addMinute(i))),
                    const SizedBox(width: 8),
                    Expanded(child: SoftButton(label: 'Reset', height: 42, onTap: () => _resetTimer(i))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(Palette p) {
    final isPrep = _page == 0;
    final isLast = _page == _stepCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: [
          if (!isPrep) ...[
            GlassIconButton(icon: CupertinoIcons.chevron_left, size: 54, semanticLabel: 'Previous step', onTap: () => _goTo(_page - 1)),
            const SizedBox(width: 10),
          ],
          Pressable(
            onTap: _openAsk,
            semanticLabel: 'Ask Genie',
            child: Glass(
              radius: 27,
              shadow: false,
              child: SizedBox(
                height: 54,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    const Icon(CupertinoIcons.sparkles, size: 18, color: Brand.orange),
                    const SizedBox(width: 6),
                    Text('Ask', style: T.headline),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GenieButton(
              label: isPrep ? 'Let\'s cook' : isLast ? 'Finish' : 'Next step',
              icon: isLast ? CupertinoIcons.checkmark_alt : CupertinoIcons.chevron_right,
              height: 54,
              onTap: () => _goTo(_page + 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _KenBurns extends StatefulWidget {
  const _KenBurns({required this.child, required this.seed});
  final Widget child;
  final int seed;

  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const aligns = [Alignment.topLeft, Alignment.bottomRight, Alignment.centerLeft, Alignment.topRight, Alignment.bottomLeft];
    final a = aligns[widget.seed % aligns.length];
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.scale(
        scale: 1.04 + 0.1 * Curves.easeInOut.transform(_c.value),
        alignment: a,
        child: child,
      ),
      child: widget.child,
    );
  }
}
