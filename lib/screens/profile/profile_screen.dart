import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';
import '../../widgets/profile_editors.dart';
import 'allergy_editor_screen.dart';

/// Account, diet profile, meal log, cooking settings and privacy controls.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final user = app.user;
    final allergies = app.profile.allergies;

    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Profile'),
            border: null,
            backgroundColor: p.bg.withValues(alpha: 0.8),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Insets.page, 4, Insets.page, 0),
            sliver: SliverList.list(children: [
              _AccountCard(user: user, verified: app.emailVerified),
              if (app.healthConsent) ...[
                const SizedBox(height: 14),
                const _TodayCard(),
              ],
            ]),
          ),
          SliverToBoxAdapter(
            child: Column(
              children: [
                _section(
                  context,
                  'Diet',
                  [
                    _tile(
                      context,
                      icon: CupertinoIcons.exclamationmark_shield_fill,
                      color: p.red,
                      title: 'Allergies',
                      value: !app.healthConsent
                          ? 'Off'
                          : allergies.isEmpty
                              ? 'None'
                              : allergies.map((a) => a.allergen.label).join(', '),
                      onTap: () => _push(context, const AllergyEditorScreen()),
                    ),
                    _tile(
                      context,
                      icon: CupertinoIcons.leaf_arrow_circlepath,
                      color: p.green,
                      title: 'Diet & routine',
                      value: app.healthConsent
                          ? '${app.profile.dietType.label} · ${app.profile.dailyCalorieGoal} kcal'
                          : 'Off',
                      onTap: () => _push(context, const DietRoutineScreen()),
                    ),
                    if (app.healthConsent)
                      _tile(
                        context,
                        icon: CupertinoIcons.chart_bar_fill,
                        color: Brand.orange,
                        title: 'Meal log',
                        value: '${app.mealLog.length} in 30 days',
                        onTap: () => _push(context, const MealLogScreen()),
                      ),
                  ],
                ),
                _section(
                  context,
                  'Cooking',
                  [
                    _switch(context, CupertinoIcons.speaker_2_fill, p.blue, 'Read steps aloud', app.readAloud, app.setReadAloud),
                    _switch(context, CupertinoIcons.mic_fill, Brand.pink, 'Voice commands', app.voiceCommands, app.setVoiceCommands),
                    _switch(context, CupertinoIcons.sun_max_fill, p.yellow, 'Keep screen on', app.keepAwake, app.setKeepAwake),
                  ],
                  footer: 'Say “next”, “back”, “repeat”, “start timer” or ask a question while cooking.',
                ),
                _section(context, 'Appearance', [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: SizedBox(
                      width: double.infinity,
                      child: CupertinoSlidingSegmentedControl<AppearanceMode>(
                        groupValue: app.appearance,
                        onValueChanged: (m) => m == null ? null : app.setAppearance(m),
                        children: {
                          for (final m in AppearanceMode.values)
                            m: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(m.label)),
                        },
                      ),
                    ),
                  ),
                ]),
                _section(
                  context,
                  'Privacy',
                  [
                    _switch(context, CupertinoIcons.lock_shield_fill, p.green, 'Store health data', app.healthConsent,
                        (v) => _setConsent(context, v)),
                    if (app.healthConsent)
                      _tile(
                        context,
                        icon: CupertinoIcons.trash_fill,
                        color: p.orange,
                        title: 'Delete health data',
                        onTap: () => _deleteHealth(context),
                      ),
                  ],
                  footer: 'Allergies, diet and meals are kept in your private account and used only to tailor recipes. '
                      'Links, photos and prompts are sent to Google Gemini to make recipes. Location is used only while Nearby is open.',
                ),
                _section(context, 'Account', [
                  _tile(context,
                      icon: CupertinoIcons.pencil, color: p.blue, title: 'Edit name', onTap: () => _editName(context)),
                  _tile(context,
                      icon: CupertinoIcons.square_arrow_right,
                      color: p.secondary,
                      title: 'Log out',
                      onTap: () => _logout(context)),
                  _tile(context,
                      icon: CupertinoIcons.person_crop_circle_badge_xmark,
                      color: p.red,
                      title: 'Delete account',
                      destructive: true,
                      onTap: () => _deleteAccount(context)),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 6, 32, 0),
                  child: Text(
                    'Recipes are written by AI from the video, photo or prompt you give. Nutrition is an estimate. '
                    'Creators are credited and their videos stay on their platform.',
                    textAlign: TextAlign.center,
                    style: T.caption.copyWith(color: p.tertiary),
                  ),
                ),
                const SizedBox(height: Insets.tabBarClearance + 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page));

  Widget _section(BuildContext context, String title, List<Widget> children, {String? footer}) {
    final p = Palette.of(context);
    return CupertinoListSection.insetGrouped(
      backgroundColor: p.bg,
      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(16)),
      separatorColor: p.separator,
      header: Text(title.toUpperCase(), style: T.footnote.copyWith(color: p.secondary)),
      footer: footer == null ? null : Text(footer, style: T.footnote.copyWith(color: p.secondary)),
      children: children,
    );
  }

  Widget _icon(IconData icon, Color color) => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 17, color: CupertinoColors.white),
      );

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    String? value,
    bool destructive = false,
    required VoidCallback onTap,
  }) {
    final p = Palette.of(context);
    return CupertinoListTile(
      leading: _icon(icon, color),
      title: Text(title, style: T.body.copyWith(color: destructive ? p.red : p.label)),
      additionalInfo: value == null
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body.copyWith(color: p.secondary)),
            ),
      trailing: destructive ? null : const CupertinoListTileChevron(),
      onTap: onTap,
    );
  }

  Widget _switch(BuildContext context, IconData icon, Color color, String title, bool value, ValueChanged<bool> onChanged) {
    final p = Palette.of(context);
    return CupertinoListTile(
      leading: _icon(icon, color),
      title: Text(title, style: T.body.copyWith(color: p.label)),
      trailing: CupertinoSwitch(value: value, activeTrackColor: Brand.orange, onChanged: onChanged),
    );
  }

  Future<void> _setConsent(BuildContext context, bool v) async {
    final app = context.appRead;
    if (v) {
      await app.setConsent(true);
      return;
    }
    final ok = await confirm(
      context,
      title: 'Stop storing health data?',
      message: 'Your allergies, diet and meal log will be deleted. Recipes will no longer be checked for your allergies.',
      action: 'Turn off',
      destructive: true,
    );
    if (ok) await app.setConsent(false);
  }

  Future<void> _deleteHealth(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Delete health data?',
      message: 'This permanently deletes your allergies, diet profile and meal log from your account.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await context.appRead.deleteHealthData();
    if (context.mounted) showToast(context, 'Health data deleted', icon: CupertinoIcons.trash);
  }

  Future<void> _editName(BuildContext context) async {
    final app = context.appRead;
    final name = await _prompt(context, title: 'Your name', initial: app.user?.name ?? '', action: 'Save');
    if (name != null && name.trim().isNotEmpty) await app.updateName(name);
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await confirm(context, title: 'Log out?', message: 'Your recipes stay safe in your account.', action: 'Log out');
    if (ok && context.mounted) await context.appRead.logout();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Delete your account?',
      message: 'This permanently deletes your account, recipes, photos, health data and meal log. It can\'t be undone.',
      action: 'Continue',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final pw = await _prompt(
      context,
      title: 'Enter your password',
      message: 'To confirm it\'s you.',
      action: 'Delete',
      obscure: true,
      destructive: true,
    );
    if (pw == null || pw.isEmpty || !context.mounted) return;
    try {
      await context.appRead.deleteAccount(pw);
    } on AuthException catch (e) {
      if (context.mounted) await alert(context, title: 'Couldn\'t delete account', message: e.message);
    } catch (_) {
      if (context.mounted) {
        await alert(context, title: 'Couldn\'t delete account', message: 'Check your connection and try again.');
      }
    }
  }

  static Future<String?> _prompt(
    BuildContext context, {
    required String title,
    String? message,
    String initial = '',
    required String action,
    bool obscure = false,
    bool destructive = false,
  }) {
    return showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => _PromptDialog(
        title: title,
        message: message,
        initial: initial,
        action: action,
        obscure: obscure,
        destructive: destructive,
      ),
    );
  }
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.message,
    required this.initial,
    required this.action,
    required this.obscure,
    required this.destructive,
  });
  final String title;
  final String? message;
  final String initial;
  final String action;
  final bool obscure;
  final bool destructive;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(widget.title),
      content: Column(children: [
        if (widget.message != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(widget.message!)),
        const SizedBox(height: 12),
        CupertinoTextField(
          controller: _c,
          autofocus: true,
          obscureText: widget.obscure,
          autofillHints: widget.obscure ? const [AutofillHints.password] : const [AutofillHints.name],
          textCapitalization: widget.obscure ? TextCapitalization.none : TextCapitalization.words,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
      ]),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        CupertinoDialogAction(
          isDefaultAction: !widget.destructive,
          isDestructiveAction: widget.destructive,
          onPressed: () => Navigator.pop(context, _c.text),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.user, required this.verified});
  final UserAccount? user;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Glass(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(children: [
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.warm),
              child: Text(user?.initials ?? '?', style: T.title2.copyWith(color: CupertinoColors.white)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user?.name ?? '', style: T.title3, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(user?.email ?? '', style: T.subhead.copyWith(color: p.secondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ]),
          if (!verified) ...[
            const SizedBox(height: 12),
            Row(children: [
              Icon(CupertinoIcons.envelope_badge, size: 16, color: p.orange),
              const SizedBox(width: 8),
              Expanded(child: Text('Email not verified', style: T.footnote.copyWith(color: p.secondary))),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(28, 28),
                onPressed: () async {
                  await context.appRead.resendVerification();
                  if (context.mounted) showToast(context, 'Verification email sent', icon: CupertinoIcons.envelope_fill);
                },
                child: Text('Resend', style: T.footnoteBold.copyWith(color: Brand.orange)),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Today's calories against the goal. All values are estimates (NF5).
class _TodayCard extends StatelessWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final now = DateTime.now();
    final eaten = app.caloriesOn(now);
    final goal = app.profile.dailyCalorieGoal;
    final week = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    final maxDay = week.map(app.caloriesOn).fold<int>(goal, (a, b) => a > b ? a : b);

    return SurfaceCard(
      child: Row(
        children: [
          Ring(
            progress: goal == 0 ? 0 : eaten / goal,
            size: 92,
            stroke: 9,
            gradient: Brand.warm,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$eaten', style: T.headline),
              Text('of $goal', style: T.caption.copyWith(color: p.secondary)),
            ]),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Today · kcal (est.)', style: T.footnoteBold.copyWith(color: p.secondary)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 52,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final d in week)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                height: maxDay == 0 ? 2 : (36 * app.caloriesOn(d) / maxDay).clamp(2, 36).toDouble(),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(3),
                                  gradient: d.day == now.day ? Brand.warm : null,
                                  color: d.day == now.day ? null : p.fillStrong,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('MTWTFSS'[d.weekday - 1], style: T.caption.copyWith(color: p.tertiary, fontSize: 10)),
                            ],
                          ),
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

/// Diet type, calorie goal and meal routine (F1.3, F1.4).
class DietRoutineScreen extends StatelessWidget {
  const DietRoutineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Diet & routine'),
            previousPageTitle: 'Profile',
            border: null,
            backgroundColor: p.bg.withValues(alpha: 0.8),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(Insets.page, 4, Insets.page, MediaQuery.paddingOf(context).bottom + 40),
            sliver: SliverList.list(
              children: !app.healthConsent
                  ? [
                      EmptyState(
                        icon: CupertinoIcons.lock_shield,
                        title: 'Health data is off',
                        message: 'Allow Recipe Genie to store your diet so ideas fit your routine.',
                        action: 'Allow',
                        onAction: () => app.setConsent(true),
                      ),
                    ]
                  : [
                      Text('Diet', style: T.headline),
                      const SizedBox(height: 10),
                      DietTypeGrid(
                        value: app.profile.dietType,
                        onChanged: (d) => app.updateProfile(app.profile.copyWith(dietType: d)),
                      ),
                      const SizedBox(height: 24),
                      RoutineEditor(profile: app.profile, onChanged: app.updateProfile),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The last 30 days of logged meals, grouped by day.
class MealLogScreen extends StatelessWidget {
  const MealLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = Palette.of(context);
    final byDay = <DateTime, List<MealLogEntry>>{};
    for (final m in app.mealLog) {
      byDay.putIfAbsent(DateTime(m.at.year, m.at.month, m.at.day), () => []).add(m);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));

    String dayLabel(DateTime d) {
      final today = DateTime.now();
      final t = DateTime(today.year, today.month, today.day);
      final diff = t.difference(d).inDays;
      if (diff == 0) return 'Today';
      if (diff == 1) return 'Yesterday';
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return '${weekdays[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';
    }

    return CupertinoPageScaffold(
      backgroundColor: p.bg,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Meal log'),
            previousPageTitle: 'Profile',
            border: null,
            backgroundColor: p.bg.withValues(alpha: 0.8),
          ),
          if (days.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: CupertinoIcons.chart_bar,
                title: 'No meals logged',
                message: 'When you finish cooking, choose “Log to today’s meals” to track it here.',
              ),
            )
          else
            SliverToBoxAdapter(
              child: Column(children: [
                for (final d in days)
                  CupertinoListSection.insetGrouped(
                    backgroundColor: p.bg,
                    decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(16)),
                    separatorColor: p.separator,
                    header: Row(children: [
                      Expanded(child: Text(dayLabel(d).toUpperCase(), style: T.footnote.copyWith(color: p.secondary))),
                      Text('${byDay[d]!.fold<int>(0, (s, m) => s + m.calories)} kcal',
                          style: T.footnote.copyWith(color: p.secondary)),
                    ]),
                    children: [
                      for (final m in byDay[d]!)
                        Dismissible(
                          key: ValueKey(m.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: p.red,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: const Icon(CupertinoIcons.trash, color: CupertinoColors.white),
                          ),
                          onDismissed: (_) => app.removeMeal(m),
                          child: CupertinoListTile(
                            leading: Text(m.emoji, style: const TextStyle(fontSize: 24)),
                            title: Text(m.title, style: T.body.copyWith(color: p.label)),
                            subtitle: Text(
                              '${m.slot.label} · ${m.at.hour.toString().padLeft(2, '0')}:${m.at.minute.toString().padLeft(2, '0')}',
                              style: T.footnote.copyWith(color: p.secondary),
                            ),
                            additionalInfo: Text('${m.calories} kcal', style: T.subhead.copyWith(color: p.secondary)),
                          ),
                        ),
                    ],
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(32, 4, 32, MediaQuery.paddingOf(context).bottom + 30),
                  child: Text('Swipe left to remove a meal. Calories are estimates.',
                      textAlign: TextAlign.center, style: T.caption.copyWith(color: p.tertiary)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
