import 'package:flutter/cupertino.dart';

import 'core/theme.dart';
import 'screens/onboarding/setup_screen.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'screens/shell.dart';
import 'state/app_state.dart';
import 'widgets/components.dart';

class RecipeGenieApp extends StatelessWidget {
  const RecipeGenieApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: Builder(builder: (context) {
        final mode = context.app.appearance;
        final platform = MediaQuery.platformBrightnessOf(context);
        final brightness = switch (mode) {
          AppearanceMode.system => platform,
          AppearanceMode.light => Brightness.light,
          AppearanceMode.dark => Brightness.dark,
        };
        return CupertinoApp(
          title: 'Recipe Genie',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(brightness),
          builder: (context, child) => DefaultTextStyle(
            style: CupertinoTheme.of(context).textTheme.textStyle,
            child: child!,
          ),
          home: const RootGate(),
        );
      }),
    );
  }
}

/// Routes between splash, welcome, first-run setup and the main app.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final Widget page;
    if (!app.authResolved) {
      page = const SplashScreen(key: ValueKey('splash'));
    } else if (!app.signedIn) {
      page = const WelcomeScreen(key: ValueKey('welcome'));
    } else if (app.userDoc == null) {
      page = const SplashScreen(key: ValueKey('loading'));
    } else if (!app.setupComplete) {
      page = const SetupScreen(key: ValueKey('setup'));
    } else {
      page = const AppShell(key: ValueKey('shell'));
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(anim), child: child),
      ),
      child: page,
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      child: Stack(
        children: [
          Positioned.fill(child: AmbientBackground()),
          Center(child: GenieOrb(size: 96)),
        ],
      ),
    );
  }
}

/// Shown when the app was built without `flutterfire configure`.
class FirebaseSetupApp extends StatelessWidget {
  const FirebaseSetupApp({super.key, required this.error});
  final String error;

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.dark),
      home: Builder(builder: (context) {
        final p = Palette.of(context);
        return CupertinoPageScaffold(
          child: Stack(
            children: [
              const Positioned.fill(child: AmbientBackground()),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const GenieOrb(size: 72),
                      const SizedBox(height: 24),
                      Text('Connect Firebase', style: T.largeTitle.copyWith(color: p.label)),
                      const SizedBox(height: 12),
                      Text(
                        'Recipe Genie needs a Firebase project for accounts, your library and the AI recipe engine.\n\n'
                        'From the project folder run:\n\n'
                        'flutterfire configure --platforms=ios,android\n\n'
                        'then rebuild the app. See README.md for the full setup.',
                        style: T.callout.copyWith(color: p.secondary),
                      ),
                      const SizedBox(height: 20),
                      Text(error, style: T.caption.copyWith(color: p.tertiary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
