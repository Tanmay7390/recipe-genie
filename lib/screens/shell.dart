import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../widgets/glass.dart';
import 'genie/genie_flow.dart';
import 'home/home_screen.dart';
import 'library/library_screen.dart';
import 'nearby/nearby_screen.dart';
import 'profile/profile_screen.dart';

enum AppTab {
  genie('Genie', CupertinoIcons.sparkles, CupertinoIcons.sparkles),
  library('Library', CupertinoIcons.book, CupertinoIcons.book_fill),
  nearby('Nearby', CupertinoIcons.location, CupertinoIcons.location_fill),
  profile('Profile', CupertinoIcons.person_crop_circle, CupertinoIcons.person_crop_circle_fill);

  const AppTab(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.select, required super.child});
  final void Function(AppTab tab) select;

  static ShellScope? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppTab _tab = AppTab.genie;
  final _built = <AppTab>{AppTab.genie};
  final _keys = {for (final t in AppTab.values) t: GlobalKey<NavigatorState>()};

  void _select(AppTab t) {
    if (t == _tab) {
      // Re-tapping a tab pops it back to its root, like iOS.
      _keys[t]!.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _tab = t;
      _built.add(t);
    });
  }

  Widget _root(AppTab t) => switch (t) {
        AppTab.genie => const HomeScreen(),
        AppTab.library => const LibraryScreen(),
        AppTab.nearby => const NearbyScreen(),
        AppTab.profile => const ProfileScreen(),
      };

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ShellScope(
      select: _select,
      child: NavigatorPopHandler(
        onPopWithResult: (_) => _keys[_tab]!.currentState?.maybePop(),
        child: CupertinoPageScaffold(
          resizeToAvoidBottomInset: false,
          child: Stack(
            children: [
              IndexedStack(
                index: _tab.index,
                children: [
                  for (final t in AppTab.values)
                    _built.contains(t)
                        ? HeroMode(
                            // Only the visible tab takes part in hero flights, so the
                            // same recipe shown in two tabs never clashes.
                            enabled: t == _tab,
                            child: HeroControllerScope.none(
                              child: CupertinoTabView(navigatorKey: _keys[t], builder: (_) => _root(t)),
                            ),
                          )
                        : const SizedBox.shrink(),
                ],
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: 16,
                right: 16,
                bottom: keyboard ? -120 : MediaQuery.paddingOf(context).bottom + 6,
                child: _TabBar(
                  current: _tab,
                  onSelect: _select,
                  onCapture: () => openCapture(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.current, required this.onSelect, required this.onCapture});
  final AppTab current;
  final ValueChanged<AppTab> onSelect;
  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    const h = 64.0;
    return Row(
      children: [
        Expanded(
          child: Glass(
            radius: h / 2,
            child: SizedBox(
              height: h,
              child: LayoutBuilder(builder: (context, c) {
                final w = (c.maxWidth - 8) / AppTab.values.length;
                return Stack(
                  children: [
                    // Selection lens, sliding between tabs.
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutBack,
                      left: 4 + w * current.index,
                      top: 4,
                      bottom: 4,
                      width: w,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.isDark ? const Color(0x24FFFFFF) : const Color(0x14000000),
                          borderRadius: BorderRadius.circular(h / 2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const SizedBox(width: 4),
                        for (final t in AppTab.values)
                          SizedBox(
                            width: w,
                            child: Semantics(
                              selected: t == current,
                              button: true,
                              label: t.label,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onSelect(t),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AnimatedScale(
                                      scale: t == current ? 1.08 : 1,
                                      duration: const Duration(milliseconds: 250),
                                      curve: Curves.easeOutBack,
                                      child: Icon(
                                        t == current ? t.activeIcon : t.icon,
                                        size: 24,
                                        color: t == current ? Brand.orange : p.label,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      t.label,
                                      style: T.caption.copyWith(
                                        fontSize: 10.5,
                                        fontWeight: t == current ? FontWeight.w600 : FontWeight.w500,
                                        color: t == current ? Brand.orange : p.label,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Pressable(
          onTap: onCapture,
          scale: 0.9,
          semanticLabel: 'Quick capture',
          child: Container(
            width: h,
            height: h,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: Brand.genie,
              boxShadow: [BoxShadow(color: Brand.pink.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 8))],
              border: Border.all(color: const Color(0x40FFFFFF), width: 0.8),
            ),
            child: const Icon(CupertinoIcons.camera_fill, color: CupertinoColors.white, size: 26),
          ),
        ),
      ],
    );
  }
}
