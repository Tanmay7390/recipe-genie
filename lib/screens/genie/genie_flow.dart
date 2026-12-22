// Entry points for getting a recipe (F2, F3). Every path is at most two taps
// from the home screen: input → Genie works → recipe card.

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/genie_service.dart';
import '../../services/link_parser.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import '../recipe/recipe_screen.dart';
import 'mood_results_screen.dart';
import 'processing_screen.dart';

/// Routes free text: a supported link becomes a video import, anything else
/// is a mood prompt.
Future<void> startFromText(BuildContext context, String text, {InputMode mode = InputMode.chat}) async {
  final t = text.trim();
  if (t.isEmpty) return;
  if (LinkParser.looksLikeLink(t)) {
    final link = LinkParser.parse(t);
    if (link == null) {
      await alert(
        context,
        title: 'Link not supported',
        message: 'Paste a public Instagram Reel, TikTok or YouTube video link.',
      );
      return;
    }
    return startVideo(context, link);
  }
  return startMood(context, t, mode: mode);
}

Future<void> startVideo(BuildContext context, VideoLink link) {
  final app = context.appRead;
  final stages = app.genie.stagesFor(SourceKind.video);
  return pushProcessing<Recipe>(
    context,
    ProcessingScreen<Recipe>(
      title: link.platform == SourcePlatform.youtube ? 'Watching the video' : 'Reading the ${link.platform.label} post',
      subtitle: link.url.host.replaceFirst('www.', ''),
      icon: link.platform.icon,
      stages: stages,
      task: (progress) async {
        final r = await app.genie.fromVideo(link, app.profile, onProgress: progress);
        progress(stages.length - 1);
        app.warningsFor(r);
        return r;
      },
      onDone: (ctx, r) => openRecipe(ctx, r, replace: true),
      fallbacks: [
        ProcessingFallback('Snap a photo instead', CupertinoIcons.camera, (ctx) => startPhoto(ctx, ImageSource.camera, replace: true)),
        ProcessingFallback('Describe it instead', CupertinoIcons.text_bubble, (ctx) => askForMood(ctx, replace: true)),
      ],
    ),
  );
}

Future<void> startPhoto(BuildContext context, ImageSource source, {bool replace = false}) async {
  final app = context.appRead;
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 82);
  } on PlatformException catch (e) {
    if (context.mounted) {
      await alert(
        context,
        title: source == ImageSource.camera ? 'Camera unavailable' : 'Photos unavailable',
        message: e.code.contains('denied')
            ? 'Allow access in Settings to use this. You can still paste a link or describe a dish.'
            : 'You can paste a link or describe a dish instead.',
      );
    }
    return;
  }
  if (file == null || !context.mounted) return;
  final bytes = await file.readAsBytes();
  final mime = file.mimeType ?? (file.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
  final id = 'p_${DateTime.now().millisecondsSinceEpoch}';
  final stages = app.genie.stagesFor(SourceKind.photo);
  final path = file.path;

  if (!context.mounted) return;
  await pushProcessing<Recipe>(
    context,
    replace: replace,
    ProcessingScreen<Recipe>(
      title: 'Looking at your dish',
      icon: CupertinoIcons.camera_fill,
      stages: stages,
      preview: Image.memory(bytes, fit: BoxFit.cover),
      task: (progress) async {
        // Upload the photo while Gemini works on it.
        final upload = app.uploadPhoto(bytes, '$id.jpg').catchError((Object _) => null);
        final r = await app.genie.fromPhoto(bytes, mime, app.profile, recipeId: id, onProgress: progress);
        final url = await upload;
        return r.copyWith(
          imageUrl: url ?? path,
          source: r.source.copyWith(photoUrl: url),
        );
      },
      onDone: (ctx, r) => openRecipe(ctx, r, replace: true),
      fallbacks: [
        ProcessingFallback('Try another photo', CupertinoIcons.camera, (ctx) => startPhoto(ctx, source, replace: true)),
        ProcessingFallback('Describe it instead', CupertinoIcons.text_bubble, (ctx) => askForMood(ctx, replace: true)),
      ],
    ),
  );
}

Future<void> startMood(BuildContext context, String prompt, {InputMode mode = InputMode.chat, bool replace = false}) {
  final app = context.appRead;
  return pushProcessing<MoodResult>(
    context,
    replace: replace,
    ProcessingScreen<MoodResult>(
      title: 'Finding your dish',
      subtitle: '"$prompt"',
      icon: CupertinoIcons.sparkles,
      stages: app.genie.stagesFor(SourceKind.mood),
      task: (progress) => app.genie.suggestByMood(prompt, app.profile, onProgress: progress),
      onDone: (ctx, r) => Navigator.of(ctx).pushReplacement(
        CupertinoPageRoute<void>(builder: (_) => MoodResultsScreen(prompt: prompt, result: r, mode: mode)),
      ),
      fallbacks: [
        ProcessingFallback('Say it differently', CupertinoIcons.text_bubble, (ctx) => askForMood(ctx, replace: true, initial: prompt)),
      ],
    ),
  );
}

Future<void> startIdea(BuildContext context, MoodIdea idea, String prompt, InputMode mode) {
  final app = context.appRead;
  return pushProcessing<Recipe>(
    context,
    ProcessingScreen<Recipe>(
      title: 'Writing ${idea.title}',
      icon: CupertinoIcons.pencil_outline,
      emoji: idea.emoji,
      stages: const ['Choosing ingredients', 'Writing the steps', 'Checking your allergies'],
      task: (progress) async {
        final r = await app.genie.recipeForIdea(idea, prompt, app.profile, mode: mode, onProgress: progress);
        progress(2);
        return r;
      },
      onDone: (ctx, r) => openRecipe(ctx, r, replace: true),
    ),
  );
}

Future<void> openRecipe(BuildContext context, Recipe r, {bool replace = false}) {
  final route = CupertinoPageRoute<void>(builder: (_) => RecipeScreen(recipe: r));
  final nav = Navigator.of(context, rootNavigator: true);
  return replace ? nav.pushReplacement(route) : nav.push(route);
}

Future<void> pushProcessing<R>(BuildContext context, ProcessingScreen<R> screen, {bool replace = false}) {
  HapticFeedback.mediumImpact();
  final route = PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, _, _) => screen,
    transitionsBuilder: (_, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: ScaleTransition(
        scale: Tween(begin: 1.04, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
  final nav = Navigator.of(context, rootNavigator: true);
  return replace ? nav.pushReplacement(route) : nav.push(route);
}

// ───────────────────────────── Quick capture ─────────────────────────────

Future<void> openCapture(BuildContext context) async {
  HapticFeedback.mediumImpact();
  final choice = await showCupertinoModalPopup<int>(
    context: context,
    builder: (ctx) => const _CaptureSheet(),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case 0:
      await startPhoto(context, ImageSource.camera);
    case 1:
      await startPhoto(context, ImageSource.gallery);
    case 2:
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!context.mounted) return;
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty) {
        await alert(context, title: 'Nothing to paste', message: 'Copy a reel or video link first, then try again.');
        return;
      }
      await startFromText(context, text);
    case 3:
      final said = await listenForPrompt(context);
      if (said != null && context.mounted) await startFromText(context, said, mode: InputMode.voice);
  }
}

class _CaptureSheet extends StatelessWidget {
  const _CaptureSheet();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    const items = [
      (CupertinoIcons.camera_fill, 'Take photo', 'Snap a dish'),
      (CupertinoIcons.photo_fill_on_rectangle_fill, 'Choose photo', 'From your library'),
      (CupertinoIcons.link, 'Paste link', 'Reel, TikTok, YouTube'),
      (CupertinoIcons.mic_fill, 'Speak', 'Tell Genie your mood'),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Glass(
          radius: 32,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 36, height: 5, decoration: BoxDecoration(color: p.fillStrong, borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 14),
              Text('What are we cooking?', style: T.title3),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.45,
                children: [
                  for (var i = 0; i < items.length; i++)
                    Pressable(
                      onTap: () => Navigator.pop(context, i),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(20)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(gradient: Brand.genie, borderRadius: BorderRadius.circular(12)),
                              child: Icon(items[i].$1, color: CupertinoColors.white, size: 20),
                            ),
                            const Spacer(),
                            Text(items[i].$2, style: T.headline),
                            Text(items[i].$3, style: T.footnote.copyWith(color: p.secondary)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SoftButton(label: 'Cancel', onTap: () => Navigator.pop(context)),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Typed mood ─────────────────────────────

Future<void> askForMood(BuildContext context, {bool replace = false, String? initial}) async {
  final text = await showCupertinoModalPopup<String>(
    context: context,
    builder: (_) => _MoodInputSheet(initial: initial),
  );
  if (text == null || text.trim().isEmpty || !context.mounted) {
    if (replace && context.mounted) Navigator.of(context).maybePop();
    return;
  }
  await startMood(context, text, replace: replace);
}

class _MoodInputSheet extends StatefulWidget {
  const _MoodInputSheet({this.initial});
  final String? initial;

  @override
  State<_MoodInputSheet> createState() => _MoodInputSheetState();
}

class _MoodInputSheetState extends State<_MoodInputSheet> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Glass(
            radius: 28,
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Describe the dish or your mood', style: T.headline),
                const SizedBox(height: 12),
                CupertinoTextField(
                  controller: _c,
                  autofocus: true,
                  minLines: 2,
                  maxLines: 4,
                  placeholder: 'e.g. creamy pasta with mushrooms, 20 minutes',
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(16)),
                  style: T.body.copyWith(color: p.label),
                  textInputAction: TextInputAction.go,
                  onSubmitted: (v) => Navigator.pop(context, v),
                ),
                const SizedBox(height: 14),
                GenieButton(label: 'Ask Genie', icon: CupertinoIcons.sparkles, onTap: () => Navigator.pop(context, _c.text)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Voice input (F3.2) ─────────────────────────────

/// Listens to the user and returns what they said (or null).
Future<String?> listenForPrompt(BuildContext context, {String title = 'What are you craving?'}) async {
  final voice = context.appRead.voice;
  final ok = await voice.ensureListeningAvailable();
  if (!context.mounted) return null;
  if (!ok) {
    await alert(
      context,
      title: 'Voice isn\'t available',
      message: 'Allow microphone and speech recognition in Settings, or type your request instead.',
    );
    return null;
  }
  return showCupertinoModalPopup<String>(context: context, builder: (_) => _ListenSheet(title: title));
}

class _ListenSheet extends StatefulWidget {
  const _ListenSheet({required this.title});
  final String title;

  @override
  State<_ListenSheet> createState() => _ListenSheetState();
}

class _ListenSheetState extends State<_ListenSheet> {
  String _words = '';
  bool _final = false;
  late final voice = context.appRead.voice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    HapticFeedback.mediumImpact();
    await voice.listen(
      onWords: (w, isFinal) {
        if (!mounted) return;
        setState(() {
          _words = w;
          _final = isFinal;
        });
        if (isFinal && w.trim().isNotEmpty) {
          Future.delayed(const Duration(milliseconds: 450), () {
            if (mounted) Navigator.pop(context, w);
          });
        }
      },
      onDone: () {
        if (mounted && !_final && _words.trim().isNotEmpty) Navigator.pop(context, _words);
      },
    );
  }

  @override
  void dispose() {
    voice.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Glass(
          radius: 32,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.title, style: T.title3),
              const SizedBox(height: 4),
              Text('Try "something spicy in 20 minutes"', style: T.subhead.copyWith(color: p.secondary)),
              const SizedBox(height: 10),
              ValueListenableBuilder<double>(
                valueListenable: voice.soundLevel,
                builder: (_, level, _) => GenieOrb(size: 96, active: true, level: ((level + 2) / 12).clamp(0, 1)),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: Text(
                  _words.isEmpty ? 'Listening…' : _words,
                  key: ValueKey(_words.isEmpty),
                  textAlign: TextAlign.center,
                  style: T.title3.copyWith(color: _words.isEmpty ? p.tertiary : p.label, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: SoftButton(label: 'Cancel', onTap: () => Navigator.pop(context))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GenieButton(
                      label: 'Done',
                      height: 50,
                      onTap: _words.trim().isEmpty ? null : () => Navigator.pop(context, _words),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
