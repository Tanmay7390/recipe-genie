import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/voice_service.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';

class ChatLine {
  ChatLine(this.text, {required this.fromUser, this.isError = false});
  final String text;
  final bool fromUser;
  final bool isError;
}

/// Mid-cook chat with Genie (F5.4). The log lives in the cooking session so
/// the conversation carries on between openings.
class AskGenieSheet extends StatefulWidget {
  const AskGenieSheet({
    super.key,
    required this.scrollController,
    required this.log,
    required this.stepLabel,
    required this.onAsk,
    required this.voice,
  });

  final ScrollController scrollController;
  final List<ChatLine> log;
  final String stepLabel;
  final Future<String> Function(String question) onAsk;
  final VoiceService voice;

  @override
  State<AskGenieSheet> createState() => _AskGenieSheetState();
}

class _AskGenieSheetState extends State<AskGenieSheet> {
  final _c = TextEditingController();
  bool _thinking = false;
  bool _listening = false;

  static const _suggestions = [
    'Is it too salty? How do I fix it?',
    'How do I know it\'s done?',
    'The sauce is too thick',
    'What can I use instead?',
    'Can I make this ahead?',
  ];

  @override
  void dispose() {
    _c.dispose();
    if (_listening) widget.voice.stopListening();
    super.dispose();
  }

  Future<void> _send(String q) async {
    final text = q.trim();
    if (text.isEmpty || _thinking) return;
    HapticFeedback.lightImpact();
    _c.clear();
    setState(() => _thinking = true);
    _scrollToEnd();
    await widget.onAsk(text);
    if (!mounted) return;
    setState(() => _thinking = false);
    _scrollToEnd();
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = widget.scrollController;
        if (c.hasClients) {
          c.animateTo(c.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }
      });

  Future<void> _mic() async {
    if (_listening) {
      await widget.voice.stopListening();
      setState(() => _listening = false);
      return;
    }
    setState(() => _listening = true);
    final ok = await widget.voice.listen(
      onWords: (w, isFinal) {
        if (!mounted) return;
        _c.text = w;
        if (isFinal) {
          setState(() => _listening = false);
          _send(w);
        }
      },
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!ok && mounted) {
      setState(() => _listening = false);
      showToast(context, 'Allow the microphone to ask by voice', icon: CupertinoIcons.mic_slash_fill);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return CupertinoPageScaffold(
      backgroundColor: p.isDark ? const Color(0xFF111113) : const Color(0xFFF2F2F7),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.genie),
                    child: const Icon(CupertinoIcons.sparkles, color: CupertinoColors.white, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ask Genie', style: T.headline),
                        Text(widget.stepLabel, style: T.caption.copyWith(color: p.secondary)),
                      ],
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Done', style: T.headline.copyWith(color: Brand.orange)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: widget.scrollController,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  if (widget.log.isEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Stuck? Ask about taste, timing, texture or swaps.', style: T.subhead.copyWith(color: p.secondary)),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final s in _suggestions) Pill(label: s, onTap: () => _send(s))],
                    ),
                  ],
                  for (final l in widget.log) _bubble(p, l),
                  if (_thinking)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        decoration: BoxDecoration(color: p.cardHigh, borderRadius: BorderRadius.circular(20)),
                        child: const CupertinoActivityIndicator(radius: 8),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12, 6, 12, MediaQuery.viewInsetsOf(context).bottom + 8),
              child: Glass(
                radius: 26,
                shadow: false,
                padding: const EdgeInsets.fromLTRB(16, 2, 6, 2),
                child: Row(
                  children: [
                    Expanded(
                      child: CupertinoTextField.borderless(
                        controller: _c,
                        placeholder: _listening ? 'Listening…' : 'Ask anything about this step',
                        style: T.body.copyWith(color: p.label),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                      ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(36, 36),
                      onPressed: _mic,
                      child: Icon(_listening ? CupertinoIcons.stop_circle_fill : CupertinoIcons.mic_fill,
                          color: _listening ? Brand.pink : p.secondary),
                    ),
                    Pressable(
                      onTap: () => _send(_c.text),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.genie),
                        child: const Icon(CupertinoIcons.arrow_up, color: CupertinoColors.white, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(Palette p, ChatLine l) {
    return Align(
      alignment: l.fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: l.fromUser ? Brand.genie : null,
          color: l.fromUser ? null : (l.isError ? p.red.withValues(alpha: 0.15) : p.cardHigh),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(l.fromUser ? 20 : 6),
            bottomRight: Radius.circular(l.fromUser ? 6 : 20),
          ),
        ),
        child: Text(l.text, style: T.callout.copyWith(color: l.fromUser ? CupertinoColors.white : p.label)),
      ),
    );
  }
}
