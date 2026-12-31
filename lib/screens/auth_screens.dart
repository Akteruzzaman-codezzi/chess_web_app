import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'live_screen.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'player/tournaments_screen.dart';

String? requiredText(BuildContext context, String? value) =>
    value == null || value.trim().isEmpty ? context.t('required') : null;

String? emailText(BuildContext context, String? value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value?.trim() ?? '') ? null : context.t('badEmail');

class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});
  @override
  Widget build(BuildContext context) => SegmentedButton<String>(
    segments: const [
      ButtonSegment(value: 'en', label: Text('English')),
      ButtonSegment(value: 'bn', label: Text('বাংলা')),
    ],
    selected: {context.session.language},
    showSelectedIcon: false,
    onSelectionChanged: (v) => context.session.setLanguage(v.first),
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    final session = context.session;
    final navigator = Navigator.of(context);
    try {
      final challenge = await session.login(_email.text.trim(), _password.text);
      if (challenge != null) {
        await navigator.push(MaterialPageRoute<void>(builder: (_) => MfaScreen(challenge)));
      }
    } on ApiException catch (e) {
      if (e.status != 401) rethrow;
      if (mounted) context.notify(context.t('badLogin'));
    }
  }

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Logo(size: 88)),
                    const SizedBox(height: 12),
                    Text(
                      context.t('app'),
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(color: Bcf.deep, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username],
                      decoration: InputDecoration(labelText: context.t('email')),
                      validator: (v) => emailText(context, v),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(labelText: context.t('password')),
                      validator: (v) => v == null || v.isEmpty ? context.t('required') : null,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => _open(const ForgotPasswordScreen()),
                        child: Text(context.t('forgot')),
                      ),
                    ),
                    ActionButton(label: context.t('signIn'), action: _signIn),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _open(const RegisterScreen()),
                      child: Text(context.t('register')),
                    ),
                    TextButton(
                      onPressed:
                          () => _open(
                            Scaffold(
                              appBar: AppBar(
                                title: Text(context.t('tournaments')),
                                actions: [
                                  Builder(
                                    builder:
                                        (context) => IconButton(
                                          icon: const Icon(Icons.sensors),
                                          tooltip: context.t('live'),
                                          onPressed:
                                              () => Navigator.push(
                                                context,
                                                MaterialPageRoute<void>(builder: (_) => const LiveScreen()),
                                              ),
                                        ),
                                  ),
                                ],
                              ),
                              body: const PublicTournamentList(),
                            ),
                          ),
                      child: Text(context.t('browse')),
                    ),
                    const SizedBox(height: 16),
                    const Center(child: LanguageToggle()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class MfaScreen extends StatefulWidget {
  const MfaScreen(this.challenge, {super.key});
  final String challenge;
  @override
  State<MfaScreen> createState() => _MfaScreenState();
}

class _MfaScreenState extends State<MfaScreen> {
  final _code = TextEditingController();
  bool _recovery = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final value = _code.text.trim();
    if (value.isEmpty) return;
    try {
      await context.session.completeMfa(
        widget.challenge,
        code: _recovery ? null : value,
        recoveryCode: _recovery ? value : null,
      );
    } on ApiException catch (e) {
      if (e.status != 401) rethrow;
      if (mounted) context.notify(context.t('badLogin'));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('mfaTitle'))),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(context.t('mfaHelp')),
        const SizedBox(height: 16),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: _recovery ? TextInputType.text : TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          decoration: InputDecoration(labelText: context.t(_recovery ? 'recoveryCode' : 'code')),
        ),
        const SizedBox(height: 16),
        ActionButton(label: context.t('verify'), action: _verify),
        TextButton(
          onPressed:
              () => setState(() {
                _recovery = !_recovery;
                _code.clear();
              }),
          child: Text(context.t(_recovery ? 'useCode' : 'useRecovery')),
        ),
      ],
    ),
  );
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('forgot'))),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(context.t('forgotHelp')),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: context.t('email')),
            validator: (v) => emailText(context, v),
          ),
          const SizedBox(height: 16),
          ActionButton(
            label: context.t('send'),
            action: () async {
              if (!_form.currentState!.validate()) return;
              await context.api.send(
                'POST',
                '/api/v1/auth/forgot-password',
                body: {'email': _email.text.trim()},
                auth: false,
              );
              if (!context.mounted) return;
              context.notify(context.t('sent'));
              Navigator.pop(context);
            },
          ),
        ],
      ),
    ),
  );
}

/// The API has no self-registration, so this asks the federation to open a record.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label,
    int max, {
    String? Function(String?)? validator,
    TextInputType? keyboard,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      maxLength: max,
      minLines: lines,
      maxLines: lines,
      keyboardType: keyboard,
      validator: validator,
      decoration: InputDecoration(labelText: context.t(label), counterText: ''),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('registerTitle'))),
    body: Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.t('registerHelp')),
            const SizedBox(height: 16),
            _field(_name, 'name', 100, validator: (v) => requiredText(context, v)),
            _field(
              _email,
              'email',
              200,
              keyboard: TextInputType.emailAddress,
              validator: (v) => emailText(context, v),
            ),
            _field(_phone, 'phone', 30, keyboard: TextInputType.phone),
            _field(_message, 'message', 2000, lines: 4, validator: (v) => requiredText(context, v)),
            ActionButton(
              label: context.t('send'),
              action: () async {
                if (!_form.currentState!.validate()) return;
                await context.api.send(
                  'POST',
                  '/api/v1/public/inquiries',
                  auth: false,
                  body: {
                    'name': _name.text.trim(),
                    'email': _email.text.trim(),
                    'phone': _phone.text.trim(),
                    'kind': 'Membership',
                    'subject': 'Player registration request (mobile app)',
                    'message': _message.text.trim(),
                  },
                );
                if (!context.mounted) return;
                context.notify(context.t('sent'));
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
