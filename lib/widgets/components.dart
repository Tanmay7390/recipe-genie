import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/models.dart';
import 'glass.dart';

// ───────────────────────────── Buttons ─────────────────────────────

class GenieButton extends StatelessWidget {
  const GenieButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.loading = false,
    this.gradient = Brand.genie,
    this.height = 56,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool loading;
  final Gradient gradient;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null || loading;
    return Pressable(
      onTap: disabled ? null : onTap,
      scale: 0.97,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: onTap == null ? 0.45 : 1,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: [
              BoxShadow(color: Brand.pink.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10)),
            ],
          ),
          child: Center(
            child: loading
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, color: CupertinoColors.white, size: 20),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.headline.copyWith(color: CupertinoColors.white),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.height = 50,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final c = color ?? p.label;
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(color: p.fill, borderRadius: BorderRadius.circular(height / 2)),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: c), const SizedBox(width: 8)],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline.copyWith(color: c))),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Chips ─────────────────────────────

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    this.icon,
    this.emoji,
    this.color,
    this.selected = false,
    this.onTap,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final String? emoji;
  final Color? color;
  final bool selected;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final fg = selected ? CupertinoColors.white : (color ?? p.label);
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 14, vertical: dense ? 5 : 9),
      decoration: BoxDecoration(
        gradient: selected ? Brand.genie : null,
        color: selected ? null : (color?.withValues(alpha: 0.14) ?? p.fill),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (emoji != null) ...[Text(emoji!, style: TextStyle(fontSize: dense ? 12 : 15)), const SizedBox(width: 6)],
          if (icon != null) ...[Icon(icon, size: dense ? 13 : 15, color: fg), const SizedBox(width: 5)],
          Text(label, style: (dense ? T.captionBold : T.subheadBold).copyWith(color: fg)),
        ],
      ),
    );
    return onTap == null ? chip : Pressable(onTap: onTap, child: chip);
  }
}

class MetaItem extends StatelessWidget {
  const MetaItem({super.key, required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Palette.of(context).secondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Text(label, style: T.footnote.copyWith(color: c)),
      ],
    );
  }
}

// ───────────────────────────── Imagery ─────────────────────────────

/// A recipe's hero image: photo when there is one, otherwise designed
/// emoji artwork on a dish-specific gradient.
class RecipeImage extends StatelessWidget {
  const RecipeImage({super.key, required this.recipe, this.fit = BoxFit.cover, this.emojiSize = 64});
  final Recipe recipe;
  final BoxFit fit;
  final double emojiSize;

  @override
  Widget build(BuildContext context) => DishImage(
        url: recipe.imageUrl,
        emoji: recipe.emoji,
        seed: recipe.title,
        fit: fit,
        emojiSize: emojiSize,
      );
}

class DishImage extends StatelessWidget {
  const DishImage({super.key, required this.url, required this.emoji, required this.seed, this.fit = BoxFit.cover, this.emojiSize = 64});
  final String? url;
  final String emoji;
  final String seed;
  final BoxFit fit;
  final double emojiSize;

  @override
  Widget build(BuildContext context) {
    final art = EmojiArt(emoji: emoji, seed: seed, size: emojiSize);
    final u = url;
    if (u == null || u.isEmpty) return art;
    if (u.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: u,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 250),
        placeholder: (_, _) => art,
        errorWidget: (_, _, _) => art,
      );
    }
    return Image.file(File(u), fit: fit, errorBuilder: (_, _, _) => art);
  }
}

class EmojiArt extends StatelessWidget {
  const EmojiArt({super.key, required this.emoji, required this.seed, this.size = 64});
  final String emoji;
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final g = Brand.dishGradient(seed);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -size * 0.4,
            top: -size * 0.3,
            child: Container(
              width: size * 2.2,
              height: size * 2.2,
              decoration: BoxDecoration(shape: BoxShape.circle, color: CupertinoColors.white.withValues(alpha: 0.12)),
            ),
          ),
          Center(
            child: Text(
              emoji,
              style: TextStyle(
                fontSize: size,
                shadows: [Shadow(color: const Color(0x40000000), blurRadius: size * 0.4, offset: Offset(0, size * 0.1))],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Genie orb ─────────────────────────────

/// Animated, glowing orb — Genie's "presence". Pulses faster when [active].
class GenieOrb extends StatefulWidget {
  const GenieOrb({super.key, this.size = 120, this.active = false, this.level = 0});
  final double size;
  final bool active;

  /// 0–1 audio level, makes the orb breathe with the user's voice.
  final double level;

  @override
  State<GenieOrb> createState() => _GenieOrbState();
}

class _GenieOrbState extends State<GenieOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * 2 * pi;
          final pulse = (widget.active ? 0.06 : 0.025) * sin(t * (widget.active ? 4 : 2)) + widget.level * 0.18;
          final s = widget.size * (1 + pulse);
          return SizedBox(
            width: widget.size * 1.5,
            height: widget.size * 1.5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Glow
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: widget.size * 0.22, sigmaY: widget.size * 0.22),
                  child: Container(
                    width: s * 0.95,
                    height: s * 0.95,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        transform: GradientRotation(t),
                        colors: const [Brand.orange, Brand.pink, Brand.violet, Brand.orange],
                      ),
                    ),
                  ),
                ),
                // Body
                Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      transform: GradientRotation(-t * 0.7),
                      colors: const [Brand.violet, Brand.orange, Brand.pink, Brand.violet],
                    ),
                  ),
                ),
                // Glassy highlight
                Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.35, -0.45),
                      radius: 0.9,
                      colors: [CupertinoColors.white.withValues(alpha: 0.75), CupertinoColors.white.withValues(alpha: 0.0)],
                      stops: const [0, 0.6],
                    ),
                  ),
                ),
                Icon(CupertinoIcons.sparkles, color: CupertinoColors.white, size: widget.size * 0.32),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Soft colour fields behind glass surfaces.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, this.intensity = 1});
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final a = (p.isDark ? 0.42 : 0.30) * intensity;
    Widget blob(Color c, double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.withValues(alpha: a)),
        );
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
        child: Stack(
          children: [
            Positioned(top: -120, left: -80, child: blob(Brand.orange, 320)),
            Positioned(top: -60, right: -120, child: blob(Brand.violet, 300)),
            Positioned(top: 160, left: 120, child: blob(Brand.pink, 220)),
          ],
        ),
      ),
    );
  }
}

class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style, this.gradient = Brand.genie, this.textAlign});
  final String text;
  final TextStyle style;
  final Gradient gradient;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (b) => gradient.createShader(Rect.fromLTWH(0, 0, b.width, b.height)),
        child: Text(text, style: style, textAlign: textAlign),
      );
}

// ───────────────────────────── Layout helpers ─────────────────────────────

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.subtitle});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.page, 28, Insets.page, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: T.title3),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: T.subhead.copyWith(color: p.secondary)),
                ],
              ],
            ),
          ),
          if (action != null)
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 0),
              onPressed: onAction,
              child: Text(action!, style: T.subheadBold.copyWith(color: Brand.orange)),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.fill),
            child: Icon(icon, size: 34, color: p.secondary),
          ),
          const SizedBox(height: 18),
          Text(title, style: T.title3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: T.subhead.copyWith(color: p.secondary), textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 22),
            GenieButton(label: action!, onTap: onAction, expand: false, height: 48),
          ],
        ],
      ),
    );
  }
}

class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.value, this.onChanged, this.size = 16});
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: onChanged == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onChanged!(i);
                  },
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.08),
              child: AnimatedScale(
                scale: i <= value ? 1 : 0.9,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(
                  i <= value ? CupertinoIcons.star_fill : CupertinoIcons.star,
                  size: size,
                  color: i <= value ? p.yellow : p.tertiary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Circular progress ring (timers, calorie goal).
class Ring extends StatelessWidget {
  const Ring({
    super.key,
    required this.progress,
    this.size = 120,
    this.stroke = 10,
    this.gradient = Brand.genie,
    this.child,
    this.track,
  });

  final double progress;
  final double size;
  final double stroke;
  final Gradient gradient;
  final Widget? child;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: progress.clamp(0, 1)),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => CustomPaint(
          painter: _RingPainter(v, stroke, gradient, track ?? p.fill),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.gradient, this.track);
  final double v;
  final double stroke;
  final Gradient gradient;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, 2 * pi, false, Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    if (v <= 0) return;
    canvas.drawArc(
      r,
      -pi / 2,
      2 * pi * v,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: -pi / 2,
          endAngle: 3 * pi / 2,
          colors: gradient.colors,
          transform: const GradientRotation(-pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.track != track;
}

// ───────────────────────────── Toast ─────────────────────────────

/// Glass toast that drops from the top, like iOS system banners.
void showToast(BuildContext context, String message, {IconData icon = CupertinoIcons.checkmark_circle_fill, Color? color}) {
  final overlay = Navigator.of(context, rootNavigator: true).overlay;
  if (overlay == null) return;
  HapticFeedback.lightImpact();
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (ctx) => _Toast(message: message, icon: icon, color: color, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({required this.message, required this.icon, required this.onDone, this.color});
  final String message;
  final IconData icon;
  final Color? color;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420), reverseDuration: const Duration(milliseconds: 260));

  @override
  void initState() {
    super.initState();
    _c.forward();
    Future.delayed(const Duration(milliseconds: 2200), () async {
      if (!mounted) return;
      await _c.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final top = MediaQuery.paddingOf(context).top + 8;
    final anim = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
    return Positioned(
      top: top,
      left: 24,
      right: 24,
      child: AnimatedBuilder(
        animation: anim,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, -80 * (1 - anim.value)),
          child: Opacity(opacity: _c.value.clamp(0, 1), child: child),
        ),
        child: Center(
          child: Glass(
            radius: 100,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, color: widget.color ?? p.green, size: 20),
                const SizedBox(width: 8),
                Flexible(child: Text(widget.message, style: T.subheadBold.copyWith(color: p.label))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Dialog helpers ─────────────────────────────

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
  String cancel = 'Cancel',
}) async {
  final r = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(padding: const EdgeInsets.only(top: 6), child: Text(message)),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
        CupertinoDialogAction(
          isDestructiveAction: destructive,
          isDefaultAction: !destructive,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<void> alert(BuildContext context, {required String title, required String message}) =>
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(padding: const EdgeInsets.only(top: 6), child: Text(message)),
        actions: [CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );

extension SourceLabel on RecipeSource {
  String get label => switch (kind) {
        SourceKind.video => 'From ${creator ?? platform?.label ?? 'a video'}',
        SourceKind.photo => 'Genie\'s version from your photo',
        SourceKind.mood => prompt != null ? 'For "${prompt!}"' : 'Picked by Genie',
      };

  IconData get icon => switch (kind) {
        SourceKind.video => platform?.icon ?? CupertinoIcons.play_circle,
        SourceKind.photo => CupertinoIcons.camera,
        SourceKind.mood => CupertinoIcons.sparkles,
      };
}
