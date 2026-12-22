import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/profile_editors.dart';

/// First-run setup: consent (F1.4) → allergies (F1.2) → diet & routine (F1.3).
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _busy = false;
  final Map<Allergen, Severity> _allergies = {};
  DietProfile _profile = const DietProfile();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    HapticFeedback.selectionClick();
    setState(() => _page = page);
    _pages.animateToPage(page, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }

  Future<void> _consent(bool allow) async {
    final app = context.appRead;
    setState(() => _busy = true);
    try {
      await app.setConsent(allow);
      if (allow) {
        _go(1);
      } else {
        await app.completeSetup();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    final app = context.appRead;
    setState(() => _busy = true);
    try {
      await app.updateProfile(_profile.copyWith(
        allergies: [for (final e in _allergies.entries) Allergy(e.key, e.value)]
          ..sort((a, b) => a.allergen.index.compareTo(b.allergen.index)),
      ));
      await app.completeSetup();
    } catch (e) {
      if (mounted) alert(context, title: 'Couldn\'t save', message: 'Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final name = context.app.user?.firstName ?? '';
    return CupertinoPageScaffold(
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground(intensity: 0.8)),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, Insets.page, 0),
                  child: Row(
                    children: [
                      AnimatedOpacity(
                        opacity: _page > 0 ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: CupertinoButton(
                          padding: const EdgeInsets.all(12),
                          onPressed: _page > 0 ? () => _go(_page - 1) : null,
                          child: Icon(CupertinoIcons.chevron_back, color: p.label),
                        ),
                      ),
                      const Spacer(),
                      for (var i = 0; i < 3; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: i <= _page ? Brand.genie : null,
                            color: i <= _page ? null : p.fillStrong,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      const Spacer(),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _ConsentPage(name: name, busy: _busy, onDecide: _consent),
                      _stepPage(
                        title: 'Any allergies?',
                        subtitle: 'Genie checks every recipe against these and offers safe swaps.',
                        content: [
                          AllergenGrid(
                            selected: _allergies,
                            onToggle: (a) => setState(() {
                              _allergies.containsKey(a) ? _allergies.remove(a) : _allergies[a] = Severity.moderate;
                            }),
                          ),
                          const SizedBox(height: 20),
                          AllergySeverityList(
                            selected: _allergies,
                            onChanged: (a, s) => setState(() => _allergies[a] = s),
                          ),
                        ],
                        button: GenieButton(
                          label: _allergies.isEmpty ? 'I have no allergies' : 'Continue',
                          onTap: () => _go(2),
                        ),
                      ),
                      _stepPage(
                        title: 'How do you eat?',
                        subtitle: 'Genie uses this for mood ideas and your daily plan.',
                        content: [
                          DietTypeGrid(
                            value: _profile.dietType,
                            onChanged: (d) => setState(() => _profile = _profile.copyWith(dietType: d)),
                          ),
                          const SizedBox(height: 26),
                          RoutineEditor(profile: _profile, onChanged: (pr) => setState(() => _profile = pr)),
                        ],
                        button: GenieButton(label: 'Start cooking', icon: CupertinoIcons.sparkles, loading: _busy, onTap: _finish),
                      ),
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

  Widget _stepPage({required String title, required String subtitle, required List<Widget> content, required Widget button}) {
    final p = Palette.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, 12, Insets.page, 24),
            children: [
              Text(title, style: T.largeTitle),
              const SizedBox(height: 6),
              Text(subtitle, style: T.callout.copyWith(color: p.secondary)),
              const SizedBox(height: 24),
              ...content,
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 12), child: button),
      ],
    );
  }
}

class _ConsentPage extends StatelessWidget {
  const _ConsentPage({required this.name, required this.busy, required this.onDecide});
  final String name;
  final bool busy;
  final ValueChanged<bool> onDecide;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    const points = [
      (CupertinoIcons.lock_shield_fill, 'Stored securely in your account', 'Only you can see or change it.'),
      (CupertinoIcons.checkmark_seal_fill, 'Used only to keep you safe', 'To check recipes and tailor suggestions.'),
      (CupertinoIcons.hand_raised_fill, 'Never sold or shared', 'Not with advertisers or anyone else.'),
      (CupertinoIcons.trash_fill, 'Delete any time', 'One tap in Profile → Privacy.'),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.page, 24, Insets.page, 24),
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(gradient: Brand.genie, borderRadius: BorderRadius.circular(20)),
                child: const Icon(CupertinoIcons.heart_fill, color: CupertinoColors.white, size: 30),
              ),
              const SizedBox(height: 20),
              Text(name.isEmpty ? 'Your health data,\nyour rules' : 'Hi $name — your health data, your rules', style: T.largeTitle),
              const SizedBox(height: 10),
              Text(
                'Allergies and diet are special category data under UK GDPR. Recipe Genie needs your explicit consent '
                'to store them.',
                style: T.callout.copyWith(color: p.secondary),
              ),
              const SizedBox(height: 28),
              for (final pt in points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(pt.$1, color: Brand.orange, size: 24),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pt.$2, style: T.headline),
                            Text(pt.$3, style: T.subhead.copyWith(color: p.secondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.page, 8, Insets.page, 4),
          child: GenieButton(label: 'Allow and continue', loading: busy, onTap: () => onDecide(true)),
        ),
        CupertinoButton(
          onPressed: busy ? null : () => onDecide(false),
          child: Text('Not now', style: T.headline.copyWith(color: p.secondary)),
        ),
      ],
    );
  }
}
