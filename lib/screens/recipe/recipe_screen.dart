import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/allergy_checker.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import '../cooking/cooking_screen.dart';
import '../nearby/nearby_screen.dart';
import '../profile/allergy_editor_screen.dart';

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key, required this.recipe});
  final Recipe recipe;

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  late Recipe _base = widget.recipe;
  late int _servings = widget.recipe.servings;
  final Map<String, Ingredient> _swaps = {};
  final Set<String> _have = {};
  final _scroll = ScrollController();
  final _offset = ValueNotifier<double>(0);

  static const _heroHeight = 380.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _offset.value = _scroll.offset);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = context.appRead;
      app.addHistory(_base);
      final illustrated = await app.illustrate(_base);
      if (illustrated != null && mounted) setState(() => _base = illustrated);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _offset.dispose();
    super.dispose();
  }

  Recipe get _applied => context.appRead.allergyChecker.applySwaps(_base, _swaps);

  Recipe get _scaled {
    final r = _applied;
    final f = _servings / r.servings;
    if (f == 1) return r;
    return Recipe(
      id: r.id,
      title: r.title,
      subtitle: r.subtitle,
      emoji: r.emoji,
      imageUrl: r.imageUrl,
      servings: _servings,
      totalMinutes: r.totalMinutes,
      nutrition: r.nutrition,
      difficulty: r.difficulty,
      costPerServing: r.costPerServing,
      cuisine: r.cuisine,
      ingredients: [for (final i in r.ingredients) i.scaled(f)],
      steps: r.steps,
      tools: r.tools,
      tags: r.tags,
      diets: r.diets,
      swaps: r.swaps,
      source: r.source,
      createdAt: r.createdAt,
    );
  }

  List<RecipeIngredient> get _missing => [
        for (final i in _scaled.ingredients)
          if (!_have.contains(i.ingredient.id)) i,
      ];

  Future<void> _openUrl(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) showToast(context, 'Couldn\'t open the link', icon: CupertinoIcons.xmark_circle_fill, color: Palette.of(context).red);
  }

  /// BR1: cooking mode cannot start until every allergy warning has been shown.
  Future<void> _startCooking(List<AllergyWarning> warnings) async {
    final unresolved = warnings.where((w) => !_swaps.containsKey(w.item.ingredient.id)).toList();
    if (unresolved.isNotEmpty) {
      HapticFeedback.heavyImpact();
      final severe = unresolved.any((w) => w.severity == Severity.severe);
      final names = {for (final w in unresolved) '${w.item.ingredient.name} (${w.allergen.label.toLowerCase()})'};
      final go = await confirm(
        context,
        title: severe ? '⚠️ Severe allergen' : 'Allergy warning',
        message: 'This recipe still contains: ${names.join(', ')}.\n\nSwap these ingredients first, or only continue if '
            'you\'re sure it\'s safe for everyone eating.',
        action: 'Cook anyway',
        cancel: 'Review swaps',
        destructive: true,
      );
      if (!go || !mounted) return;
    }
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(fullscreenDialog: true, builder: (_) => CookingScreen(recipe: _scaled)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final app = context.app;
    final warnings = app.warningsFor(_base);
    final r = _scaled;
    final saved = app.isSaved(r.id);
    final topPad = MediaQuery.paddingOf(context).top;

    return CupertinoPageScaffold(
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(child: _hero(r)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Insets.page, 20, Insets.page, 0),
                sliver: SliverList.list(children: [
                  Text(r.title, style: T.title1),
                  if (r.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(r.subtitle, style: T.callout.copyWith(color: p.secondary)),
                  ],
                  const SizedBox(height: 14),
                  _sourceCard(r),
                  const SizedBox(height: 16),
                  _stats(r),
                  const SizedBox(height: 16),
                  _allergyCard(warnings),
                ]),
              ),
              _ingredientsSection(r),
              if (r.tools.isNotEmpty)
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader('You\'ll need'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Insets.page),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [for (final t in r.tools) Pill(label: t, icon: CupertinoIcons.wrench)],
                        ),
                      ),
                    ],
                  ),
                ),
              _stepsSection(r),
              SliverToBoxAdapter(child: _eatOutCard(r)),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(Insets.page, 18, Insets.page, MediaQuery.paddingOf(context).bottom + 110),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Nutrition and cost are estimates. Recipe Genie uses AI and can make mistakes — always check '
                    'ingredient labels, especially for allergies, and make sure food is cooked through.',
                    textAlign: TextAlign.center,
                    style: T.footnote.copyWith(color: p.tertiary),
                  ),
                ),
              ),
            ],
          ),

          // Collapsing glass title bar.
          ValueListenableBuilder<double>(
            valueListenable: _offset,
            builder: (_, o, _) {
              final t = ((o - (_heroHeight - 140)) / 60).clamp(0.0, 1.0);
              return IgnorePointer(
                ignoring: t < 0.5,
                child: Opacity(
                  opacity: t,
                  child: Glass(
                    radius: 0,
                    shadow: false,
                    border: false,
                    child: SizedBox(
                      height: topPad + 52,
                      child: Padding(
                        padding: EdgeInsets.only(top: topPad, left: 64, right: 110),
                        child: Center(
                          child: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // Floating controls.
          Positioned(
            top: topPad + 6,
            left: 12,
            right: 12,
            child: Row(
              children: [
                GlassIconButton(
                  icon: CupertinoIcons.chevron_back,
                  semanticLabel: 'Back',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                GlassIconButton(
                  icon: saved ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  iconColor: saved ? Brand.pink : null,
                  semanticLabel: saved ? 'Remove from library' : 'Save to library',
                  onTap: () {
                    app.toggleSave(_applied);
                    showToast(context, saved ? 'Removed from library' : 'Saved to library',
                        icon: saved ? CupertinoIcons.heart_slash : CupertinoIcons.heart_fill, color: Brand.pink);
                  },
                ),
                const SizedBox(width: 8),
                _menu(r),
              ],
            ),
          ),

          // Sticky start bar.
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 8,
            child: Glass(
              radius: 34,
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r.steps.length} steps', style: T.headline),
                      Text(formatMinutes(r.totalMinutes), style: T.footnote.copyWith(color: p.secondary)),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: GenieButton(
                      label: 'Start cooking',
                      icon: CupertinoIcons.play_fill,
                      height: 54,
                      onTap: () => _startCooking(warnings),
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

  Widget _hero(Recipe r) {
    return ValueListenableBuilder<double>(
      valueListenable: _offset,
      builder: (_, o, child) {
        final stretch = o < 0 ? -o : 0.0;
        return SizedBox(
          height: _heroHeight,
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            maxHeight: _heroHeight + stretch,
            child: Transform.translate(
              offset: Offset(0, o > 0 ? o * 0.45 : 0),
              child: SizedBox(height: _heroHeight + stretch, width: double.infinity, child: child),
            ),
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Hero(tag: 'img_${r.id}', child: RecipeImage(recipe: r, emojiSize: 110)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0x33000000)],
                stops: [0, 0.25, 0.7, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menu(Recipe r) {
    final app = context.appRead;
    return CupertinoMenuAnchor(
      menuChildren: [
        if (r.source.url != null)
          CupertinoMenuItem(
            leading: Icon(r.source.platform?.icon ?? CupertinoIcons.play_circle),
            onPressed: () => _openUrl(r.source.url!),
            child: Text('Open original on ${r.source.platform?.label ?? 'the web'}'),
          ),
        CupertinoMenuItem(
          leading: const Icon(CupertinoIcons.cart),
          onPressed: () => _openNearby(PlaceKind.shop),
          child: const Text('Shop for ingredients'),
        ),
        CupertinoMenuItem(
          leading: const Icon(CupertinoIcons.map_pin_ellipse),
          onPressed: () => _openNearby(PlaceKind.restaurant),
          child: const Text('Eat this nearby'),
        ),
        CupertinoMenuItem(
          leading: const Icon(CupertinoIcons.doc_on_clipboard),
          onPressed: () {
            final text = StringBuffer('${r.title} (${r.servings} servings)\n\n');
            for (final i in r.ingredients) {
              text.writeln('• ${i.amountLabel} ${i.ingredient.name}');
            }
            Clipboard.setData(ClipboardData(text: text.toString()));
            showToast(context, 'Shopping list copied', icon: CupertinoIcons.doc_on_clipboard_fill);
          },
          child: const Text('Copy shopping list'),
        ),
        const CupertinoMenuDivider(),
        CupertinoMenuItem(
          isDestructiveAction: true,
          leading: const Icon(CupertinoIcons.trash),
          onPressed: () async {
            await app.removeRecipe(r.id);
            if (mounted) Navigator.of(context).maybePop();
          },
          child: const Text('Delete recipe'),
        ),
      ],
      builder: (context, controller, _) => GlassIconButton(
        icon: CupertinoIcons.ellipsis,
        semanticLabel: 'More',
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }

  void _openNearby(PlaceKind kind) {
    final app = context.appRead;
    if (kind == PlaceKind.shop) app.setShoppingList(_base.title, _missing);
    Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(
      builder: (_) => NearbyScreen(standalone: true, initialKind: kind, dish: _base, missing: _missing),
    ));
  }

  Widget _sourceCard(Recipe r) {
    final p = Palette.of(context);
    final s = r.source;
    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(gradient: Brand.genie, borderRadius: BorderRadius.circular(12)),
            child: Icon(s.icon, color: CupertinoColors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.kind == SourceKind.video ? 'Recipe by ${s.creator ?? 'the creator'}' : s.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.subheadBold,
                ),
                Text(
                  switch (s.kind) {
                    SourceKind.video => 'From ${s.platform?.label ?? 'video'} · credited to the original creator',
                    SourceKind.photo => 'An original recipe inspired by your photo',
                    SourceKind.mood => s.inputMode == InputMode.voice ? 'Suggested from your voice request' : 'Suggested for your mood',
                  },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.footnote.copyWith(color: p.secondary),
                ),
              ],
            ),
          ),
          if (s.url != null)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 34),
              color: p.fill,
              borderRadius: BorderRadius.circular(17),
              onPressed: () => _openUrl(s.url!),
              child: Text('Watch', style: T.footnoteBold.copyWith(color: Brand.orange)),
            ),
        ],
      ),
    );
  }

  Widget _stats(Recipe r) {
    final p = Palette.of(context);
    Widget tile(IconData icon, String value, String label) => Expanded(
          child: Column(
            children: [
              Icon(icon, size: 20, color: Brand.orange),
              const SizedBox(height: 6),
              Text(value, style: T.subheadBold, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(label, style: T.caption.copyWith(color: p.secondary)),
            ],
          ),
        );
    final n = r.nutrition;
    final total = (n.protein + n.carbs + n.fat).clamp(1, 100000);
    return SurfaceCard(
      child: Column(
        children: [
          Row(
            children: [
              tile(CupertinoIcons.clock, formatMinutes(r.totalMinutes), 'Time'),
              tile(CupertinoIcons.flame, '${n.calories}', 'kcal (est.)'),
              tile(CupertinoIcons.chart_bar, r.difficulty.label, 'Difficulty'),
              tile(CupertinoIcons.money_pound, r.costPerServing > 0 ? '£${r.costPerServing.toStringAsFixed(2)}' : '—', 'per serving'),
            ],
          ),
          if (total > 1) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: [
                    Expanded(flex: n.protein.clamp(1, 1000), child: Container(color: Brand.orange)),
                    const SizedBox(width: 2),
                    Expanded(flex: n.carbs.clamp(1, 1000), child: Container(color: Brand.pink)),
                    const SizedBox(width: 2),
                    Expanded(flex: n.fat.clamp(1, 1000), child: Container(color: Brand.violet)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _macro('Protein', '${n.protein} g', Brand.orange),
                _macro('Carbs', '${n.carbs} g', Brand.pink),
                _macro('Fat', '${n.fat} g', Brand.violet),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _macro(String label, String value, Color c) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$label ', style: T.footnote.copyWith(color: Palette.of(context).secondary)),
          Text(value, style: T.footnoteBold),
        ],
      );

  Widget _allergyCard(List<AllergyWarning> warnings) {
    final p = Palette.of(context);
    final app = context.appRead;

    if (app.profile.allergies.isEmpty) {
      return Pressable(
        onTap: () => Navigator.of(context, rootNavigator: true)
            .push(CupertinoPageRoute<void>(builder: (_) => const AllergyEditorScreen())),
        child: SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(CupertinoIcons.shield, color: p.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Add your allergies and Genie will check every recipe and suggest safe swaps.',
                  style: T.subhead.copyWith(color: p.secondary),
                ),
              ),
              Icon(CupertinoIcons.chevron_right, size: 16, color: p.tertiary),
            ],
          ),
        ),
      );
    }

    if (warnings.isEmpty) {
      return SurfaceCard(
        color: p.green.withValues(alpha: 0.12),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(CupertinoIcons.checkmark_shield_fill, color: p.green),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'No allergens from your profile found. Still check labels — products vary.',
                style: T.subheadBold.copyWith(color: p.green),
              ),
            ),
          ],
        ),
      );
    }

    final unresolved = warnings.where((w) => !_swaps.containsKey(w.item.ingredient.id)).length;
    final severe = warnings.any((w) => w.severity == Severity.severe && !_swaps.containsKey(w.item.ingredient.id));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: unresolved == 0 ? p.green.withValues(alpha: 0.12) : p.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Insets.radius),
        border: Border.all(color: (unresolved == 0 ? p.green : p.red).withValues(alpha: 0.5), width: severe ? 1.6 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                unresolved == 0 ? CupertinoIcons.checkmark_shield_fill : CupertinoIcons.exclamationmark_triangle_fill,
                color: unresolved == 0 ? p.green : p.red,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  unresolved == 0
                      ? 'All allergens swapped'
                      : 'Contains ${unresolved == 1 ? 'one of your allergens' : '$unresolved of your allergens'}',
                  style: T.headline.copyWith(color: unresolved == 0 ? p.green : p.red),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final w in warnings) _warningRow(w),
        ],
      ),
    );
  }

  Widget _warningRow(AllergyWarning w) {
    final p = Palette.of(context);
    final chosen = _swaps[w.item.ingredient.id];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: w.item.ingredient.name,
                      style: T.subheadBold.copyWith(
                        decoration: chosen != null ? TextDecoration.lineThrough : null,
                        color: chosen != null ? p.secondary : p.label,
                      ),
                    ),
                    TextSpan(text: '  ${w.allergen.emoji} ${w.allergen.label}', style: T.subhead.copyWith(color: p.secondary)),
                  ]),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: w.severity.color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                child: Text(w.severity.label, style: T.captionBold.copyWith(color: w.severity.color)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (w.swaps.isEmpty)
            Text('No safe swap known — consider another dish.', style: T.footnote.copyWith(color: p.secondary))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in w.swaps)
                  Pill(
                    label: chosen?.id == s.replacement.id ? '${s.replacement.name} ✓' : 'Use ${s.replacement.name}',
                    selected: chosen?.id == s.replacement.id,
                    color: p.green,
                    onTap: () => setState(() {
                      if (chosen?.id == s.replacement.id) {
                        _swaps.remove(w.item.ingredient.id);
                      } else {
                        _swaps[w.item.ingredient.id] = s.replacement;
                        showToast(context, 'Swapped to ${s.replacement.name}', icon: CupertinoIcons.arrow_2_squarepath);
                      }
                    }),
                  ),
              ],
            ),
          if (chosen == null && w.swaps.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(w.swaps.first.why, style: T.caption.copyWith(color: p.secondary)),
          ],
        ],
      ),
    );
  }

  Widget _ingredientsSection(Recipe r) {
    final p = Palette.of(context);
    final missing = _missing;
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.page, 28, Insets.page, 4),
            child: Row(
              children: [
                Expanded(child: Text('Ingredients', style: T.title3)),
                Container(
                  decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    children: [
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(36, 36),
                        onPressed: _servings > 1 ? () => setState(() => _servings--) : null,
                        child: const Icon(CupertinoIcons.minus, size: 16),
                      ),
                      Text('$_servings ${_servings == 1 ? 'serving' : 'servings'}', style: T.subheadBold),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(36, 36),
                        onPressed: _servings < 12 ? () => setState(() => _servings++) : null,
                        child: const Icon(CupertinoIcons.plus, size: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 10),
            child: Text('Tap what you already have', style: T.footnote.copyWith(color: p.secondary)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.page),
            child: SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < r.ingredients.length; i++) ...[
                    _ingredientRow(r.ingredients[i]),
                    if (i < r.ingredients.length - 1) Container(height: 0.5, margin: const EdgeInsets.only(left: 38), color: p.separator),
                  ],
                ],
              ),
            ),
          ),
          if (missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, 12, Insets.page, 0),
              child: SoftButton(
                icon: CupertinoIcons.cart_fill,
                color: Brand.orange,
                label: _have.isEmpty ? 'Find ingredients nearby' : 'Find ${missing.length} missing nearby',
                onTap: () => _openNearby(PlaceKind.shop),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ingredientRow(RecipeIngredient i) {
    final p = Palette.of(context);
    final have = _have.contains(i.ingredient.id);
    final swapped = _swaps.values.any((s) => s.id == i.ingredient.id);
    final avoid = {for (final a in context.appRead.profile.allergies) a.allergen};
    final clash = AllergenLexicon.allergensOf(i.ingredient).intersection(avoid).isNotEmpty;
    return Pressable(
      scale: 0.99,
      onTap: () => setState(() => have ? _have.remove(i.ingredient.id) : _have.add(i.ingredient.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: have ? Brand.genie : null,
                border: have ? null : Border.all(color: p.fillStrong, width: 2),
              ),
              child: have ? const Icon(CupertinoIcons.checkmark, size: 14, color: CupertinoColors.white) : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          i.ingredient.name,
                          style: T.body.copyWith(
                            color: have ? p.secondary : p.label,
                            decoration: have ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      if (swapped) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: p.green.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(6)),
                          child: Text('Safe swap', style: T.captionBold.copyWith(color: p.green)),
                        ),
                      ] else if (clash) ...[
                        const SizedBox(width: 6),
                        Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 14, color: p.red),
                      ],
                    ],
                  ),
                  if (i.note != null) Text(i.note!, style: T.footnote.copyWith(color: p.secondary)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(i.amountLabel, style: T.subheadBold.copyWith(color: p.secondary)),
          ],
        ),
      ),
    );
  }

  Widget _stepsSection(Recipe r) {
    final p = Palette.of(context);
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader('Method', subtitle: '${r.steps.length} steps · timers built in'),
          for (var i = 0; i < r.steps.length; i++)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.page, 0, Insets.page, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Brand.orange.withValues(alpha: 0.15)),
                    child: Text('${i + 1}', style: T.subheadBold.copyWith(color: Brand.orange)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.steps[i].instruction, style: T.body),
                        if (r.steps[i].hasTimer || r.steps[i].videoTimestampSec != null) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 12,
                            children: [
                              if (r.steps[i].hasTimer)
                                MetaItem(icon: CupertinoIcons.timer, label: formatClock(r.steps[i].durationSec), color: Brand.orange),
                              if (r.steps[i].videoTimestampSec != null && r.source.url != null)
                                GestureDetector(
                                  onTap: () => _openUrl('${r.source.url}&t=${r.steps[i].videoTimestampSec}s'),
                                  child: MetaItem(icon: CupertinoIcons.play_circle, label: 'Watch this step', color: p.blue),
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
        ],
      ),
    );
  }

  Widget _eatOutCard(Recipe r) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.page, 14, Insets.page, 0),
      child: Pressable(
        onTap: () => _openNearby(PlaceKind.restaurant),
        child: SurfaceCard(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(13)),
                child: const Icon(CupertinoIcons.map_pin_ellipse, color: Brand.orange),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Not cooking tonight?', style: T.headline),
                    Text('Find restaurants near you that serve ${r.title}', style: T.footnote.copyWith(color: p.secondary)),
                  ],
                ),
              ),
              Icon(CupertinoIcons.chevron_right, size: 16, color: p.tertiary),
            ],
          ),
        ),
      ),
    );
  }
}
