import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/link_parser.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import '../../widgets/recipe_cards.dart';
import '../genie/genie_flow.dart';
import '../profile/allergy_editor_screen.dart';
import '../shell.dart';

/// Genie tab. Everything needed to get a recipe is on this one screen:
/// paste a link, snap a photo, speak or type a mood.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _c = TextEditingController();
  final _focus = FocusNode();
  bool _clipboardHasText = false;

  static const _moods = [
    ('⚡️', 'Quick', 'Something quick, ready in 15 minutes'),
    ('🛋️', 'Comfort', 'Warm comfort food for a cosy night in'),
    ('💪', 'High protein', 'A high-protein meal after the gym'),
    ('🥗', 'Light & fresh', 'Something light and fresh'),
    ('🌶️', 'Spicy', 'Something spicy and full of flavour'),
    ('🍳', 'Breakfast', 'An easy breakfast'),
    ('💷', 'On a budget', 'A cheap meal from cupboard staples'),
    ('🎉', 'Impress', 'A dinner to impress friends'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.addListener(() => setState(() {}));
    _checkClipboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClipboard();
  }

  // hasStrings doesn't read the clipboard, so iOS shows no paste prompt.
  Future<void> _checkClipboard() async {
    final has = await Clipboard.hasStrings();
    if (mounted && has != _clipboardHasText) setState(() => _clipboardHasText = has);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      showToast(context, 'Clipboard is empty', icon: CupertinoIcons.doc_on_clipboard);
      return;
    }
    final url = LinkParser.extractUrl(text);
    if (url != null && LinkParser.parse(url) != null) {
      _c.clear();
      _focus.unfocus();
      await startFromText(context, url);
      return;
    }
    _c.text = text;
    _c.selection = TextSelection.collapsed(offset: text.length);
  }

  Future<void> _submit() async {
    final t = _c.text.trim();
    if (t.isEmpty) {
      _focus.requestFocus();
      return;
    }
    _focus.unfocus();
    await startFromText(context, t);
    if (mounted) _c.clear();
  }

  Future<void> _speak() async {
    _focus.unfocus();
    final said = await listenForPrompt(context);
    if (said != null && mounted) await startFromText(context, said, mode: InputMode.voice);
  }

  void _tab(AppTab t) => ShellScope.maybeOf(context)?.select(t);

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final recent = app.history.take(10).toList();
    final saved = app.saved.take(3).toList();

    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => _focus.unfocus(),
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(Insets.page, top + 12, Insets.page, 0),
                  sliver: SliverList.list(children: [
                    _header(app, p),
                    const SizedBox(height: 22),
                    GradientText('What are we\ncooking today?', style: T.hero),
                    const SizedBox(height: 18),
                    _magicInput(p),
                    const SizedBox(height: 14),
                    _quickActions(p),
                    const SizedBox(height: 26),
                    SectionHeader('In the mood for…', subtitle: 'Three ideas that fit your diet'),
                    const SizedBox(height: 10),
                  ]),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: Insets.page),
                      itemCount: _moods.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final m = _moods[i];
                        return Pill(label: m.$2, emoji: m.$1, onTap: () => startMood(context, m.$3));
                      },
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Insets.page, 26, Insets.page, 0),
                  sliver: SliverList.list(children: [
                    _guardCard(app, p),
                    if (app.healthConsent) ...[const SizedBox(height: 12), _todayCard(app, p)],
                  ]),
                ),
                if (recent.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Insets.page, 28, Insets.page, 12),
                    sliver: SliverToBoxAdapter(
                      child: SectionHeader('Jump back in', action: 'See all', onAction: () => _tab(AppTab.library)),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 280,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: Insets.page),
                        itemCount: recent.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (_, i) {
                          final rec = recent[i];
                          return RecipeHeroCard(
                            recipe: rec.recipe,
                            width: 220,
                            badge: switch (rec.recipe.source.kind) {
                              SourceKind.video => rec.recipe.source.platform?.label ?? 'Video',
                              SourceKind.photo => 'Photo',
                              SourceKind.mood => 'Mood',
                            },
                            onTap: () => openRecipe(context, rec.recipe),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                if (saved.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Insets.page, 28, Insets.page, 0),
                    sliver: SliverList.list(children: [
                      SectionHeader('Saved', action: 'Library', onAction: () => _tab(AppTab.library)),
                      const SizedBox(height: 10),
                      SurfaceCard(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: Column(children: [
                          for (var i = 0; i < saved.length; i++) ...[
                            if (i > 0) Container(height: 0.5, margin: const EdgeInsets.only(left: 72), color: p.separator),
                            RecipeRow(recipe: saved[i].recipe, onTap: () => openRecipe(context, saved[i].recipe)),
                          ],
                        ]),
                      ),
                    ]),
                  ),
                if (recent.isEmpty && app.libraryLoaded)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Insets.page, 28, Insets.page, 0),
                    sliver: SliverToBoxAdapter(child: _howItWorks(p)),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: Insets.tabBarClearance + 20)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(AppState app, Palette p) {
    final name = app.user?.firstName ?? '';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting(DateTime.now()).toUpperCase(), style: T.overline.copyWith(color: p.secondary)),
              const SizedBox(height: 2),
              Text(name.isEmpty ? 'Hello' : name, style: T.title2, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        Pressable(
          onTap: () => _tab(AppTab.profile),
          semanticLabel: 'Profile',
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.warm),
            child: Text(app.user?.initials ?? '?', style: T.headline.copyWith(color: CupertinoColors.white)),
          ),
        ),
      ],
    );
  }

  Widget _magicInput(Palette p) {
    final text = _c.text.trim();
    final link = LinkParser.looksLikeLink(text) ? LinkParser.parse(text) : null;
    final hasText = text.isNotEmpty;
    final String hint;
    final IconData hintIcon;
    if (link != null) {
      hint = '${link.platform.label} link · Genie will read the video';
      hintIcon = link.platform.icon;
    } else if (LinkParser.looksLikeLink(text)) {
      hint = 'Only Instagram, TikTok and YouTube links work';
      hintIcon = CupertinoIcons.exclamationmark_circle;
    } else if (hasText) {
      hint = 'Mood · Genie will suggest 3 ideas';
      hintIcon = CupertinoIcons.sparkles;
    } else {
      hint = 'Paste a reel link, or say what you fancy';
      hintIcon = CupertinoIcons.link;
    }

    return Glass(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CupertinoTextField.borderless(
            controller: _c,
            focusNode: _focus,
            minLines: 1,
            maxLines: 4,
            padding: EdgeInsets.zero,
            style: T.body.copyWith(color: p.label),
            placeholder: 'e.g. “cosy pasta in 20 min” or a TikTok link',
            placeholderStyle: T.body.copyWith(color: p.tertiary),
            textInputAction: TextInputAction.go,
            keyboardType: TextInputType.text,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(hintIcon, size: 14, color: link != null ? Brand.orange : p.secondary),
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    hint,
                    key: ValueKey(hint),
                    style: T.footnote.copyWith(color: link != null ? Brand.orange : p.secondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (_clipboardHasText && !hasText)
                _inputButton(p, CupertinoIcons.doc_on_clipboard, 'Paste', _paste),
              _inputButton(p, CupertinoIcons.mic_fill, 'Speak', _speak),
              const SizedBox(width: 4),
              Pressable(
                onTap: _submit,
                semanticLabel: 'Ask Genie',
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: hasText ? Brand.genie : null,
                    color: hasText ? null : p.fill,
                  ),
                  child: Icon(CupertinoIcons.arrow_up, size: 20, color: hasText ? CupertinoColors.white : p.tertiary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _inputButton(Palette p, IconData icon, String label, VoidCallback onTap) => CupertinoButton(
        padding: const EdgeInsets.all(8),
        minimumSize: const Size(36, 36),
        onPressed: onTap,
        child: Semantics(label: label, child: Icon(icon, size: 22, color: p.secondary)),
      );

  Widget _quickActions(Palette p) {
    Widget tile(IconData icon, String title, String sub, Gradient g, VoidCallback onTap) => Expanded(
          child: Pressable(
            onTap: onTap,
            semanticLabel: title,
            child: SurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), gradient: g),
                    child: Icon(icon, color: CupertinoColors.white, size: 19),
                  ),
                  const SizedBox(height: 10),
                  Text(title, style: T.subheadBold, maxLines: 1),
                  Text(sub, style: T.caption.copyWith(color: p.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
        );
    return Row(
      children: [
        tile(CupertinoIcons.camera_fill, 'Snap', 'Fridge or a dish', Brand.warm, () => startPhoto(context, ImageSource.camera)),
        const SizedBox(width: 10),
        tile(CupertinoIcons.photo_fill, 'Photo', 'From your library', Brand.genie, () => startPhoto(context, ImageSource.gallery)),
        const SizedBox(width: 10),
        tile(CupertinoIcons.waveform, 'Speak', 'Tell me a craving',
            const LinearGradient(colors: [Brand.violet, Brand.pink]), _speak),
      ],
    );
  }

  Widget _guardCard(AppState app, Palette p) {
    final allergies = app.profile.allergies;
    final on = app.healthConsent && allergies.isNotEmpty;
    final title = on ? 'Allergy guard is on' : 'Set up your allergy guard';
    final subtitle = on
        ? allergies.map((a) => '${a.allergen.emoji} ${a.allergen.label}').join('  ')
        : app.healthConsent
            ? 'Add allergies so every recipe is checked'
            : 'Allow health data to check recipes for allergens';
    return Pressable(
      onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const AllergyEditorScreen())),
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: (on ? p.green : p.orange).withValues(alpha: 0.16)),
              child: Icon(on ? CupertinoIcons.checkmark_shield_fill : CupertinoIcons.shield, color: on ? p.green : p.orange, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.subheadBold),
                  const SizedBox(height: 2),
                  Text(subtitle, style: T.footnote.copyWith(color: p.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_right, size: 16, color: p.tertiary),
          ],
        ),
      ),
    );
  }

  Widget _todayCard(AppState app, Palette p) {
    final now = DateTime.now();
    final eaten = app.caloriesOn(now);
    final goal = app.profile.dailyCalorieGoal;
    final meals = app.mealsOn(now);
    final left = goal - eaten;
    return Pressable(
      onTap: () => _tab(AppTab.profile),
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Ring(
              progress: goal == 0 ? 0 : (eaten / goal).clamp(0, 1).toDouble(),
              size: 52,
              stroke: 6,
              gradient: Brand.warm,
              child: Text('${goal == 0 ? 0 : (eaten * 100 / goal).round()}%', style: T.captionBold),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Today', style: T.subheadBold),
                  const SizedBox(height: 2),
                  Text(
                    meals.isEmpty
                        ? 'Nothing logged yet · goal $goal kcal'
                        : left >= 0
                            ? '$eaten kcal eaten · $left left (est.)'
                            : '$eaten kcal eaten · ${-left} over goal (est.)',
                    style: T.footnote.copyWith(color: p.secondary),
                  ),
                ],
              ),
            ),
            Text(meals.map((m) => m.emoji).take(4).join(), style: const TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }

  Widget _howItWorks(Palette p) {
    Widget row(String n, String title, String sub) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.genie),
                child: Text(n, style: T.footnoteBold.copyWith(color: CupertinoColors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: T.subheadBold),
                    Text(sub, style: T.footnote.copyWith(color: p.secondary)),
                  ],
                ),
              ),
            ],
          ),
        );
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How it works', style: T.headline),
          const SizedBox(height: 6),
          row('1', 'Share a reel, snap a photo or say a mood', 'In Instagram or TikTok, tap Share → Copy link, then paste it here.'),
          row('2', 'Genie writes the recipe', 'Ingredients, steps and timers, checked against your allergies.'),
          row('3', 'Cook hands-free', 'Steps are read aloud. Say “next” to move on or ask Genie a question.'),
        ],
      ),
    );
  }
}
