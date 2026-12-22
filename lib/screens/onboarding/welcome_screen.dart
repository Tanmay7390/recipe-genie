import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../widgets/components.dart';
import 'auth_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Widget _stagger(int i, Widget child) {
    final start = (0.15 + i * 0.1).clamp(0.0, 0.8);
    final anim = CurvedAnimation(parent: _in, curve: Interval(start, (start + 0.4).clamp(0, 1), curve: Curves.easeOutCubic));
    return AnimatedBuilder(
      animation: anim,
      builder: (_, c) => Opacity(
        opacity: anim.value,
        child: Transform.translate(offset: Offset(0, 24 * (1 - anim.value)), child: c),
      ),
      child: child,
    );
  }

  void _open(bool signUp) => Navigator.of(context).push(
        CupertinoPageRoute<void>(builder: (_) => AuthScreen(signUp: signUp)),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    const features = [
      (CupertinoIcons.link, 'Paste any reel', 'Instagram, TikTok or YouTube — get the exact recipe.'),
      (CupertinoIcons.camera_fill, 'Snap a dish', 'Genie writes its own version from a photo.'),
      (CupertinoIcons.mic_fill, 'Say your mood', 'Three ideas that fit your time and diet.'),
      (CupertinoIcons.checkmark_shield_fill, 'Allergy-safe', 'Every recipe checked, with safe swaps.'),
    ];

    return CupertinoPageScaffold(
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground(intensity: 1.3)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(flex: 2),
                  _stagger(0, const GenieOrb(size: 84)),
                  const SizedBox(height: 18),
                  _stagger(1, GradientText('Recipe Genie', style: T.hero)),
                  const SizedBox(height: 10),
                  _stagger(
                    2,
                    Text(
                      'Any craving, clip or photo becomes a guided meal.',
                      style: T.title3.copyWith(color: p.secondary, fontWeight: FontWeight.w500),
                    ),
                  ),
                  const Spacer(),
                  for (var i = 0; i < features.length; i++)
                    _stagger(
                      3 + i,
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(gradient: Brand.genie, borderRadius: BorderRadius.circular(13)),
                              child: Icon(features[i].$1, color: CupertinoColors.white, size: 22),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(features[i].$2, style: T.headline),
                                  Text(features[i].$3, style: T.subhead.copyWith(color: p.secondary)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Spacer(flex: 2),
                  _stagger(7, GenieButton(label: 'Get started', onTap: () => _open(true))),
                  const SizedBox(height: 6),
                  _stagger(
                    8,
                    Center(
                      child: CupertinoButton(
                        onPressed: () => _open(false),
                        child: Text('I already have an account', style: T.headline.copyWith(color: p.label)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
