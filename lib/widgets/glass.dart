// Liquid-glass building blocks: translucent, blurred, softly lit surfaces.

import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = Insets.radius,
    this.padding = EdgeInsets.zero,
    this.blur = 28,
    this.tint,
    this.shape = BoxShape.rectangle,
    this.border = true,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blur;
  final Color? tint;
  final BoxShape shape;
  final bool border;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final borderRadius = shape == BoxShape.circle ? null : BorderRadius.circular(radius);
    final clip = shape == BoxShape.circle
        ? ClipOval(child: _surface(p, borderRadius))
        : ClipRRect(borderRadius: borderRadius!, child: _surface(p, borderRadius));
    if (!shadow) return clip;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: borderRadius,
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 30, offset: const Offset(0, 10))],
      ),
      child: clip,
    );
  }

  Widget _surface(Palette p, BorderRadius? borderRadius) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(shape: shape, borderRadius: borderRadius, color: tint ?? p.glass),
          child: DecoratedBox(
            // Specular sheen across the top edge, like light on glass.
            decoration: BoxDecoration(
              shape: shape,
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.glassHighlight.withValues(alpha: p.isDark ? 0.10 : 0.35), const Color(0x00FFFFFF)],
              ),
              border: border ? Border.all(color: p.glassBorder, width: 0.6) : null,
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

/// Scales down slightly on press with a light haptic — iOS-style feedback.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapCancel: () => _set(false),
        onTapUp: (_) => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: Duration(milliseconds: _down ? 90 : 220),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: _down ? 0.85 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 40,
    this.iconColor,
    this.tint,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? iconColor;
  final Color? tint;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      scale: 0.9,
      child: Glass(
        shape: BoxShape.circle,
        tint: tint,
        shadow: false,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.48, color: iconColor ?? p.label),
        ),
      ),
    );
  }
}

/// Solid content card used for grouped content.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(Insets.card), this.radius = Insets.radius, this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(radius),
        border: p.isDark ? Border.all(color: const Color(0x14FFFFFF), width: 0.5) : null,
        boxShadow: p.isDark ? null : const [BoxShadow(color: Color(0x0D000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: child,
    );
  }
}
