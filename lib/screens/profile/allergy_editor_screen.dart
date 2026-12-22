import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import '../../widgets/profile_editors.dart';

/// Edit allergies and their severity (F1.2). Saved to Firestore straight away,
/// and only if the user has agreed to store health data (UK GDPR special
/// category data).
class AllergyEditorScreen extends StatelessWidget {
  const AllergyEditorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final selected = {for (final a in app.profile.allergies) a.allergen: a.severity};

    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Allergies'),
            border: null,
            backgroundColor: p.bg.withValues(alpha: 0.8),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(Insets.page, 4, Insets.page, MediaQuery.paddingOf(context).bottom + 40),
            sliver: SliverList.list(
              children: app.healthConsent
                  ? [
                      Text(
                        'Genie checks every recipe against these, shows a red warning before you cook, and suggests safe swaps.',
                        style: T.subhead.copyWith(color: p.secondary),
                      ),
                      const SizedBox(height: 18),
                      AllergenGrid(
                        selected: selected,
                        onToggle: (a) => selected.containsKey(a)
                            ? app.removeAllergy(a)
                            : app.upsertAllergy(Allergy(a, Severity.moderate)),
                      ),
                      const SizedBox(height: 20),
                      AllergySeverityList(
                        selected: selected,
                        onChanged: (a, s) => app.upsertAllergy(Allergy(a, s)),
                      ),
                      const SizedBox(height: 18),
                      _Note(
                        icon: CupertinoIcons.info_circle_fill,
                        text: 'Allergy checks are a helpful guide, not a guarantee. Always read product labels, '
                            'and if you have a severe allergy follow your doctor\'s advice.',
                      ),
                    ]
                  : [
                      const SizedBox(height: 12),
                      Glass(
                        radius: 24,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(CupertinoIcons.lock_shield_fill, color: Brand.orange, size: 32),
                            const SizedBox(height: 12),
                            Text('Allow health data first', style: T.title3),
                            const SizedBox(height: 6),
                            Text(
                              'Allergies are health data. Recipe Genie stores them in your private account only, '
                              'uses them only to check recipes, and you can delete them at any time.',
                              style: T.subhead.copyWith(color: p.secondary),
                            ),
                            const SizedBox(height: 18),
                            GenieButton(
                              label: 'Allow and continue',
                              icon: CupertinoIcons.checkmark_shield,
                              onTap: () => app.setConsent(true),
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
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: p.secondary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: T.footnote.copyWith(color: p.secondary))),
      ],
    );
  }
}
