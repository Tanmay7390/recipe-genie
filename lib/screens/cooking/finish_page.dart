import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';

/// End of the cooking journey: rate, save and log to the diet routine (F5.5).
class FinishPage extends StatefulWidget {
  const FinishPage({super.key, required this.recipe, required this.canLog, required this.onFinish});
  final Recipe recipe;
  final bool canLog;
  final Future<void> Function({required int rating, required bool save, required bool log}) onFinish;

  @override
  State<FinishPage> createState() => _FinishPageState();
}

class _FinishPageState extends State<FinishPage> {
  int _rating = 0;
  bool _save = true;
  late bool _log = widget.canLog;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final r = widget.recipe;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.page, 12, Insets.page, 24),
      children: [
        Center(
          child: SizedBox(
            width: 180,
            height: 180,
            child: Stack(alignment: Alignment.center, children: [
              const GenieOrb(size: 130),
              ClipOval(child: SizedBox(width: 112, height: 112, child: RecipeImage(recipe: r, emojiSize: 52))),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text('Bon appétit!', textAlign: TextAlign.center, style: T.largeTitle),
        const SizedBox(height: 6),
        Text('You cooked ${r.title}.', textAlign: TextAlign.center, style: T.callout.copyWith(color: p.secondary)),
        const SizedBox(height: 26),
        Glass(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Text('How was it?', style: T.headline),
              const SizedBox(height: 12),
              StarRating(value: _rating, size: 38, onChanged: (v) => setState(() => _rating = v)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Glass(
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              _toggle(p, CupertinoIcons.heart_fill, 'Save to library', 'Cook it again any time', _save, (v) => setState(() => _save = v)),
              Container(height: 0.5, color: p.separator),
              _toggle(
                p,
                CupertinoIcons.chart_pie_fill,
                'Log to today\'s meals',
                widget.canLog ? '${r.nutrition.calories} kcal (estimate) per serving' : 'Turn on health data in Profile to track meals',
                _log,
                widget.canLog ? (v) => setState(() => _log = v) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(CupertinoIcons.thermometer, size: 16, color: p.orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Timers are guidance only. Make sure meat, fish and eggs are cooked through and leftovers are reheated until piping hot.',
                style: T.footnote.copyWith(color: p.secondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        GenieButton(
          label: 'Done',
          icon: CupertinoIcons.checkmark_alt,
          loading: _busy,
          onTap: () async {
            setState(() => _busy = true);
            await widget.onFinish(rating: _rating, save: _save, log: _log && widget.canLog);
            if (mounted) setState(() => _busy = false);
          },
        ),
      ],
    );
  }

  Widget _toggle(Palette p, IconData icon, String title, String subtitle, bool value, ValueChanged<bool>? onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: Brand.orange, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: T.headline),
                Text(subtitle, style: T.footnote.copyWith(color: p.secondary)),
              ],
            ),
          ),
          CupertinoSwitch(value: value, activeTrackColor: Brand.orange, onChanged: onChanged),
        ],
      ),
    );
  }
}
