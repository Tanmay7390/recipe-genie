import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/components.dart';
import '../../widgets/glass.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.signUp});
  final bool signUp;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _signUp = widget.signUp;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  String? _errorField;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _errorField = null;
    });
    final app = context.appRead;
    try {
      if (_signUp) {
        await app.register(name: _name.text, email: _email.text, password: _password.text);
      } else {
        await app.login(email: _email.text, password: _password.text);
      }
      TextInput.finishAutofillContext();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = e.message;
        _errorField = e.field;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final controller = TextEditingController(text: _email.text);
    final email = await showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Reset password'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            children: [
              const Text('We\'ll email you a link to choose a new password.'),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: controller,
                placeholder: 'Email',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Send link')),
        ],
      ),
    );
    controller.dispose();
    if (email == null || !mounted) return;
    try {
      await context.appRead.sendPasswordReset(email);
      if (mounted) showToast(context, 'Check your inbox for a reset link', icon: CupertinoIcons.envelope_fill);
    } on AuthException catch (e) {
      if (mounted) alert(context, title: 'Couldn\'t send link', message: e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final mq = MediaQuery.of(context);

    Widget field({
      required TextEditingController c,
      required String placeholder,
      required IconData icon,
      required String key,
      FocusNode? focus,
      TextInputType? type,
      List<String>? hints,
      bool obscure = false,
      TextInputAction action = TextInputAction.next,
      VoidCallback? onSubmitted,
      Widget? suffix,
      TextCapitalization caps = TextCapitalization.none,
    }) {
      final hasError = _errorField == key;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Icon(icon, size: 20, color: hasError ? p.red : p.secondary),
            const SizedBox(width: 12),
            Expanded(
              child: CupertinoTextField.borderless(
                controller: c,
                focusNode: focus,
                placeholder: placeholder,
                keyboardType: type,
                autofillHints: hints,
                obscureText: obscure,
                textInputAction: action,
                textCapitalization: caps,
                autocorrect: false,
                enableSuggestions: !obscure,
                padding: const EdgeInsets.symmetric(vertical: 16),
                style: T.body.copyWith(color: p.label),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => onSubmitted?.call(),
              ),
            ),
            ?suffix,
          ],
        ),
      );
    }

    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        backgroundColor: Color(0x00000000),
        border: null,
        automaticBackgroundVisibility: false,
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground(intensity: 0.8)),
          SafeArea(
            child: ListView(
              padding: EdgeInsets.fromLTRB(Insets.page, 12, Insets.page, mq.viewInsets.bottom + 24),
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _signUp ? 'Create your account' : 'Welcome back',
                    key: ValueKey(_signUp),
                    style: T.largeTitle,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _signUp ? 'Save recipes, allergies and your meal routine.' : 'Log in to pick up where you left off.',
                  style: T.callout.copyWith(color: p.secondary),
                ),
                const SizedBox(height: 24),
                CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _signUp,
                  children: const {
                    true: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Sign up')),
                    false: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Log in')),
                  },
                  onValueChanged: (v) => setState(() {
                    _signUp = v ?? true;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 20),
                AutofillGroup(
                  child: Glass(
                    radius: 18,
                    child: Column(
                      children: [
                        AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          child: _signUp
                              ? Column(children: [
                                  field(
                                    c: _name,
                                    key: 'name',
                                    placeholder: 'Your name',
                                    icon: CupertinoIcons.person,
                                    hints: const [AutofillHints.name],
                                    caps: TextCapitalization.words,
                                    onSubmitted: _emailFocus.requestFocus,
                                  ),
                                  Container(height: 0.5, margin: const EdgeInsets.only(left: 48), color: p.separator),
                                ])
                              : const SizedBox(width: double.infinity),
                        ),
                        field(
                          c: _email,
                          key: 'email',
                          focus: _emailFocus,
                          placeholder: 'Email',
                          icon: CupertinoIcons.envelope,
                          type: TextInputType.emailAddress,
                          hints: const [AutofillHints.email],
                          onSubmitted: _passwordFocus.requestFocus,
                        ),
                        Container(height: 0.5, margin: const EdgeInsets.only(left: 48), color: p.separator),
                        field(
                          c: _password,
                          key: 'password',
                          focus: _passwordFocus,
                          placeholder: _signUp ? 'Password (8+ characters)' : 'Password',
                          icon: CupertinoIcons.lock,
                          obscure: !_showPassword,
                          hints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                          action: TextInputAction.go,
                          onSubmitted: _submit,
                          suffix: CupertinoButton(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(32, 32),
                            onPressed: () => setState(() => _showPassword = !_showPassword),
                            child: Icon(_showPassword ? CupertinoIcons.eye_slash : CupertinoIcons.eye, size: 20, color: p.secondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  child: _error == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(CupertinoIcons.exclamationmark_circle_fill, size: 16, color: p.red),
                              const SizedBox(width: 6),
                              Expanded(child: Text(_error!, style: T.footnote.copyWith(color: p.red))),
                            ],
                          ),
                        ),
                ),
                if (!_signUp)
                  Align(
                    alignment: Alignment.centerRight,
                    child: CupertinoButton(
                      onPressed: _forgot,
                      child: Text('Forgot password?', style: T.subheadBold.copyWith(color: Brand.orange)),
                    ),
                  )
                else
                  const SizedBox(height: 20),
                GenieButton(
                  label: _signUp ? 'Create account' : 'Log in',
                  loading: _busy,
                  onTap: _submit,
                ),
                const SizedBox(height: 18),
                Text(
                  'Your password is stored only as a secure hash. Allergy and diet data is saved only after you give '
                  'consent, and you can delete it at any time.',
                  textAlign: TextAlign.center,
                  style: T.footnote.copyWith(color: p.tertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
