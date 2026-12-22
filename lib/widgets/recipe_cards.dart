import 'package:flutter/cupertino.dart';

import '../core/theme.dart';
import '../models/models.dart';
import 'components.dart';
import 'glass.dart';

/// Tall card for horizontal carousels.
class RecipeHeroCard extends StatelessWidget {
  const RecipeHeroCard({super.key, required this.recipe, required this.onTap, this.width = 240, this.badge});
  final Recipe recipe;
  final VoidCallback onTap;
  final double width;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Insets.radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(tag: 'img_${recipe.id}', child: RecipeImage(recipe: recipe)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  top: 12,
                  left: 12,
                  child: Glass(
                    radius: 100,
                    shadow: false,
                    tint: const Color(0x55000000),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Text(badge!, style: T.captionBold.copyWith(color: CupertinoColors.white)),
                  ),
                ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.headline.copyWith(color: CupertinoColors.white, fontSize: 18, height: 1.2),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        MetaItem(icon: CupertinoIcons.clock, label: formatMinutes(recipe.totalMinutes), color: const Color(0xDDFFFFFF)),
                        const SizedBox(width: 10),
                        MetaItem(icon: CupertinoIcons.flame, label: '${recipe.nutrition.calories} kcal', color: const Color(0xDDFFFFFF)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grid tile for the library.
class RecipeTile extends StatelessWidget {
  const RecipeTile({super.key, required this.record, required this.onTap});
  final RecipeRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final r = record.recipe;
    return Pressable(
      onTap: onTap,
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(Insets.radius)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(tag: 'img_${r.id}', child: RecipeImage(recipe: r, emojiSize: 48)),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Glass(
                        shape: BoxShape.circle,
                        shadow: false,
                        tint: const Color(0x55000000),
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: Icon(r.source.icon, size: 14, color: CupertinoColors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.subheadBold.copyWith(height: 1.2)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      MetaItem(icon: CupertinoIcons.clock, label: formatMinutes(r.totalMinutes)),
                      const Spacer(),
                      if (record.rating > 0)
                        Row(children: [
                          Icon(CupertinoIcons.star_fill, size: 12, color: p.yellow),
                          const SizedBox(width: 3),
                          Text('${record.rating}', style: T.footnoteBold.copyWith(color: p.secondary)),
                        ]),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact row for lists.
class RecipeRow extends StatelessWidget {
  const RecipeRow({super.key, required this.recipe, required this.onTap, this.trailing, this.subtitle});
  final Recipe recipe;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(width: 64, height: 64, child: RecipeImage(recipe: recipe, emojiSize: 30)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(recipe.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                  const SizedBox(height: 3),
                  Text(
                    subtitle ?? '${formatMinutes(recipe.totalMinutes)} · ${recipe.nutrition.calories} kcal · ${recipe.cuisine}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.footnote.copyWith(color: p.secondary),
                  ),
                ],
              ),
            ),
            trailing ?? Icon(CupertinoIcons.chevron_right, size: 16, color: p.tertiary),
          ],
        ),
      ),
    );
  }
}
