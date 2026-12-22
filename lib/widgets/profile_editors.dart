// Reusable editors for allergies, diet type and routine — used in first-run
// setup and in Profile.

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/models.dart';
import 'components.dart';
import 'glass.dart';

class AllergenGrid extends StatelessWidget {
  const AllergenGrid({super.key, required this.selected, required this.onToggle});
  final Map<Allergen, Severity> selected;
  final ValueChanged<Allergen> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in Allergen.values)
          Pressable(
            onTap: () => onToggle(a),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: selected.containsKey(a) ? selected[a]!.color.withValues(alpha: 0.18) : p.fill,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: selected.containsKey(a) ? selected[a]!.color : const Color(0x00000000),
                  width: 1.4,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(a.emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Text(a.label, style: T.subheadBold.copyWith(color: p.label)),
                  if (selected.containsKey(a)) ...[
                    const SizedBox(width: 6),
                    Icon(CupertinoIcons.checkmark_circle_fill, size: 16, color: selected[a]!.color),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class SeverityControl extends StatelessWidget {
  const SeverityControl({super.key, required this.value, required this.onChanged});
  final Severity value;
  final ValueChanged<Severity> onChanged;

  @override
  Widget build(BuildContext context) => CupertinoSlidingSegmentedControl<Severity>(
        groupValue: value,
        thumbColor: value.color.withValues(alpha: 0.9),
        children: {
          for (final s in Severity.values)
            s: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Text(s.label, style: T.footnoteBold.copyWith(color: s == value ? CupertinoColors.white : null)),
            ),
        },
        onValueChanged: (s) {
          if (s != null) {
            HapticFeedback.selectionClick();
            onChanged(s);
          }
        },
      );
}

/// The selected allergies with a severity control each.
class AllergySeverityList extends StatelessWidget {
  const AllergySeverityList({super.key, required this.selected, required this.onChanged});
  final Map<Allergen, Severity> selected;
  final void Function(Allergen, Severity) onChanged;

  @override
  Widget build(BuildContext context) {
    if (selected.isEmpty) return const SizedBox.shrink();
    final p = Palette.of(context);
    final entries = selected.entries.toList()..sort((a, b) => a.key.index.compareTo(b.key.index));
    return Glass(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Text(entries[i].key.emoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(entries[i].key.label, style: T.headline)),
                  SizedBox(
                    width: 210,
                    child: SeverityControl(value: entries[i].value, onChanged: (s) => onChanged(entries[i].key, s)),
                  ),
                ],
              ),
            ),
            if (i < entries.length - 1) Container(height: 0.5, color: p.separator),
          ],
        ],
      ),
    );
  }
}

class DietTypeGrid extends StatelessWidget {
  const DietTypeGrid({super.key, required this.value, required this.onChanged});
  final DietType value;
  final ValueChanged<DietType> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.05,
      children: [
        for (final d in DietType.values)
          Pressable(
            onTap: () => onChanged(d),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: d == value ? null : p.fill,
                gradient: d == value ? Brand.genie : null,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(d.emoji, style: const TextStyle(fontSize: 28)),
                  const SizedBox(height: 6),
                  Text(
                    d.label,
                    textAlign: TextAlign.center,
                    style: T.footnoteBold.copyWith(color: d == value ? CupertinoColors.white : p.label),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class RoutineEditor extends StatelessWidget {
  const RoutineEditor({super.key, required this.profile, required this.onChanged});
  final DietProfile profile;
  final ValueChanged<DietProfile> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final r = profile.routine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your goal', style: T.footnoteBold.copyWith(color: p.secondary)),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<Goal>(
            groupValue: r.goal,
            children: {
              for (final g in Goal.values)
                g: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(g.label, style: T.footnoteBold)),
            },
            onValueChanged: (g) => g == null ? null : onChanged(profile.copyWith(routine: r.copyWith(goal: g))),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Text('Daily calories', style: T.footnoteBold.copyWith(color: p.secondary)),
            const Spacer(),
            Text('${profile.dailyCalorieGoal} kcal', style: T.headline.copyWith(color: Brand.orange)),
          ],
        ),
        CupertinoSlider(
          value: profile.dailyCalorieGoal.toDouble(),
          min: 1200,
          max: 4000,
          divisions: 56,
          activeColor: Brand.orange,
          onChanged: (v) => onChanged(profile.copyWith(dailyCalorieGoal: (v / 50).round() * 50)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text('Weekday cooking time', style: T.footnoteBold.copyWith(color: p.secondary)),
            const Spacer(),
            Text('${r.weekdayMinutes} min', style: T.headline.copyWith(color: Brand.orange)),
          ],
        ),
        CupertinoSlider(
          value: r.weekdayMinutes.toDouble(),
          min: 10,
          max: 90,
          divisions: 16,
          activeColor: Brand.orange,
          onChanged: (v) => onChanged(profile.copyWith(routine: r.copyWith(weekdayMinutes: v.round()))),
        ),
        const SizedBox(height: 14),
        Text('Meals you cook', style: T.footnoteBold.copyWith(color: p.secondary)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in MealSlot.values)
              Pill(
                label: s.label,
                icon: s.icon,
                selected: r.slots.contains(s),
                onTap: () {
                  final slots = {...r.slots};
                  slots.contains(s) ? slots.remove(s) : slots.add(s);
                  onChanged(profile.copyWith(routine: r.copyWith(slots: slots)));
                },
              ),
          ],
        ),
      ],
    );
  }
}
