import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/allergy_checker.dart';
import '../../services/genie_service.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import 'genie_flow.dart';

class MoodResultsScreen extends StatefulWidget {
  const MoodResultsScreen({super.key, required this.prompt, required this.result, required this.mode});
  final String prompt;
  final MoodResult result;
  final InputMode mode;

  @override
  State<MoodResultsScreen> createState() => _MoodResultsScreenState();
}

class _MoodResultsScreenState extends State<MoodResultsScreen> {
  @override
  void initState() {
    super.initState();
    // Most people pick the best match, so start writing it now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.result.ideas.isEmpty) return;
      final app = context.appRead;
      app.genie.prefetchIdea(widget.result.ideas.first, widget.prompt, app.profile, mode: widget.mode);
    });
  }

  final _refine = TextEditingController();

  @override
  void dispose() {
    _refine.dispose();
    super.dispose();
  }

  void _sendRefine() {
    final t = _refine.text.trim();
    if (t.isEmpty) return;
    startMood(context, '${widget.prompt}. Also: $t', mode: widget.mode, replace: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final app = context.app;
    final avoid = {for (final a in app.profile.allergies) a.allergen};

    return CupertinoPageScaffold(
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground(intensity: 0.7)),
          CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const Text('Genie\'s picks'),
                backgroundColor: p.bg.withValues(alpha: 0.6),
                border: null,
                previousPageTitle: 'Back',
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 0),
                sliver: SliverList.list(children: [
                  // The request, as a chat bubble.
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 300),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: const BoxDecoration(
                        gradient: Brand.genie,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                          bottomLeft: Radius.circular(20),
                          bottomRight: Radius.circular(6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.mode == InputMode.voice) ...[
                            const Icon(CupertinoIcons.mic_fill, size: 14, color: CupertinoColors.white),
                            const SizedBox(width: 6),
                          ],
                          Flexible(child: Text(widget.prompt, style: T.callout.copyWith(color: CupertinoColors.white))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (widget.result.understood.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final u in widget.result.understood) Pill(label: u, dense: true, icon: CupertinoIcons.checkmark),
                        if (app.profile.dietType != DietType.none)
                          Pill(label: app.profile.dietType.label, dense: true, emoji: app.profile.dietType.emoji),
                      ],
                    ),
                  const SizedBox(height: 18),
                ]),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.page),
                sliver: SliverList.separated(
                  itemCount: widget.result.ideas.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, i) {
                    final idea = widget.result.ideas[i];
                    final clashes = {
                      for (final ing in idea.mainIngredients) ...AllergenLexicon.detect(ing),
                    }.intersection(avoid);
                    return _IdeaCard(
                      idea: idea,
                      rank: i,
                      clashes: clashes,
                      onTap: () => startIdea(context, idea, widget.prompt, widget.mode),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(Insets.page, 22, Insets.page, MediaQuery.paddingOf(context).bottom + 110),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Times and calories are estimates. Tap a dish for the full recipe with an allergy check.',
                    textAlign: TextAlign.center,
                    style: T.footnote.copyWith(color: p.tertiary),
                  ),
                ),
              ),
            ],
          ),
          // Follow-up chat bar.
          Positioned(
            left: 12,
            right: 12,
            bottom: MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom + 8,
            child: Glass(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: CupertinoTextField.borderless(
                      controller: _refine,
                      placeholder: 'Not quite? e.g. "no rice", "more veg"',
                      style: T.body.copyWith(color: p.label),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendRefine(),
                    ),
                  ),
                  GlassIconButton(
                    icon: CupertinoIcons.mic_fill,
                    size: 40,
                    semanticLabel: 'Speak',
                    onTap: () async {
                      final said = await listenForPrompt(context, title: 'What should change?');
                      if (said != null && mounted) {
                        _refine.text = said;
                        _sendRefine();
                      }
                    },
                  ),
                  const SizedBox(width: 6),
                  Pressable(
                    onTap: _sendRefine,
                    child: Container(
                      width: 40,
                      height: 40,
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
    );
  }
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({required this.idea, required this.rank, required this.clashes, required this.onTap});
  final MoodIdea idea;
  final int rank;
  final Set<Allergen> clashes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Pressable(
      onTap: onTap,
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 128,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(Insets.radius)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    EmojiArt(emoji: idea.emoji, seed: idea.title, size: 58),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Glass(
                        radius: 100,
                        shadow: false,
                        tint: const Color(0x40000000),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        child: Text(
                          rank == 0 ? 'Best match' : '#${rank + 1}',
                          style: T.captionBold.copyWith(color: CupertinoColors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(idea.title, style: T.title3),
                  const SizedBox(height: 4),
                  Text(idea.description, style: T.subhead.copyWith(color: p.secondary)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      MetaItem(icon: CupertinoIcons.clock, label: formatMinutes(idea.minutes)),
                      MetaItem(icon: CupertinoIcons.flame, label: '~${idea.calories} kcal'),
                      if (idea.cuisine.isNotEmpty) MetaItem(icon: CupertinoIcons.globe, label: idea.cuisine),
                    ],
                  ),
                  if (idea.why.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(CupertinoIcons.sparkles, size: 14, color: Brand.orange),
                        const SizedBox(width: 6),
                        Expanded(child: Text(idea.why, style: T.footnoteBold.copyWith(color: Brand.orange))),
                      ],
                    ),
                  ],
                  if (clashes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 14, color: p.red),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'May contain ${clashes.map((a) => a.label.toLowerCase()).join(', ')} — Genie will suggest swaps',
                            style: T.footnoteBold.copyWith(color: p.red),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
