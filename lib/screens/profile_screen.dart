import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'auth_screens.dart';
import 'player/tournament_screen.dart';

typedef _Data = ({Json? profile, Json? ratings});

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  /// Published profile and ratings. The API publishes neither for juniors.
  Future<_Data> _load(BuildContext context) async {
    final api = context.api;
    final number = context.session.player?.bcfNumber;
    if (number == null) return (profile: null, ratings: null);
    try {
      return (
        profile: await api.get('/api/v1/public/players/$number') as Json,
        ratings: await api.get('/api/v1/public/ratings/players/$number') as Json,
      );
    } on ApiException catch (e) {
      if (e.status != 404 && !e.offline) rethrow;
      return (profile: null, ratings: null);
    }
  }

  @override
  Widget build(BuildContext context) => AsyncView<_Data>(
    load: () => _load(context),
    builder: (context, data, reload) {
      final session = context.session;
      final me = session.me!;
      final player = session.player;
      final profile = data.profile;
      final current = (data.ratings?['current'] as List? ?? []).cast<Json>();
      final history = (data.ratings?['history'] as List? ?? []).cast<Json>();
      final tournaments = (profile?['tournaments'] as List? ?? []).cast<Json>();
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player == null ? me.displayName : context.pick(player.nameEn, player.nameBn),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Fact(context.t('email'), me.email),
                if (player == null)
                  Text(context.t('notPlayer'), style: const TextStyle(color: Bcf.muted))
                else ...[
                  Fact(context.t('bcfId'), player.bcfNumber?.toString()),
                  StatusChip(context.t('status.${player.status}'), color: StatusChip.colorFor(player.status)),
                ],
                if (profile != null) ...[
                  Fact(
                    context.t('district'),
                    context.pick(profile['districtEn'] as String?, profile['districtBn'] as String?),
                  ),
                  Fact(context.t('title'), profile['title'] as String?),
                  Fact(context.t('fideId'), profile['fideId'] as String?),
                ],
              ],
            ),
          ),
        ),
        if (player != null) ...[
          Section(context.t('ratings')),
          if (data.ratings == null)
            Empty(context.t('privateProfile'), 8)
          else if (current.isEmpty)
            Empty(context.t('noRatings'), 8),
          if (current.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in current)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      child: Column(
                        children: [
                          Text(
                            '${r['rating']}',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Bcf.primary,
                            ),
                          ),
                          Text(context.t('rating.${r['type']}'), style: const TextStyle(color: Bcf.muted)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          if (history.isNotEmpty) Section(context.t('ratingHistory')),
          for (final h in history.take(20))
            ListTile(
              dense: true,
              title: Text(
                context.pick(h['nameEn'] as String?, h['nameBn'] as String?).isEmpty
                    ? context.t('rating.${h['type']}')
                    : context.pick(h['nameEn'] as String?, h['nameBn'] as String?),
              ),
              subtitle: Text('${context.t('rating.${h['type']}')} · ${context.day(date(h['createdAt']))}'),
              trailing: Text('${h['before']} → ${h['after']}'),
            ),
          if (tournaments.isNotEmpty) Section(context.t('results')),
          for (final t in tournaments)
            ListTile(
              dense: true,
              title: Text(context.pick(t['nameEn'] as String?, t['nameBn'] as String?)),
              subtitle: Text(context.day(date(t['startDate']))),
              trailing:
                  t['rank'] == null
                      ? const Icon(Icons.chevron_right)
                      : Text(
                        '${context.t('rank')} ${context.number(t['rank'] as int)} · ${context.number(t['points'] as num)}',
                      ),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => TournamentScreen(
                        t['id'] as String,
                        name: context.pick(t['nameEn'] as String?, t['nameBn'] as String?),
                      )),
                  ),
            ),
        ],
        Section(context.t('language')),
        const Align(alignment: AlignmentDirectional.centerStart, child: LanguageToggle()),
        Section(context.t('security')),
        if (me.mfaEnabled)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(context.t('mfaOn')))
        else
          OutlinedButton(
            onPressed:
                () =>
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MfaSetupScreen())),
            child: Text(context.t('mfaTurnOn')),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed:
              () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const ChangePasswordScreen()),
              ),
          child: Text(context.t('changePassword')),
        ),
        const SizedBox(height: 8),
        ActionButton(label: context.t('signOut'), icon: Icons.logout, action: session.logout),
      ];
    },
  );
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('changePassword'))),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: _current,
          obscureText: true,
          decoration: InputDecoration(labelText: context.t('currentPassword')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _new,
          obscureText: true,
          decoration: InputDecoration(labelText: context.t('newPassword')),
        ),
        const SizedBox(height: 16),
        ActionButton(
          label: context.t('save'),
          action: () async {
            await context.api.post('/api/v1/account/change-password', {
              'currentPassword': _current.text,
              'newPassword': _new.text,
            });
            if (!context.mounted) return;
            context.notify(context.t('saved'));
            Navigator.pop(context);
          },
        ),
      ],
    ),
  );
}

class MfaSetupScreen extends StatefulWidget {
  const MfaSetupScreen({super.key});
  @override
  State<MfaSetupScreen> createState() => _MfaSetupScreenState();
}

class _MfaSetupScreenState extends State<MfaSetupScreen> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  String? _key;
  List<String>? _recovery;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('mfaTitle'))),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (_recovery != null) ...[
          Text(context.t('recoveryCodes')),
          const SizedBox(height: 12),
          SelectableText(
            _recovery!.join('\n'),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
          ),
          const SizedBox(height: 16),
          ActionButton(
            label: context.t('done'),
            action: () async {
              final navigator = Navigator.of(context);
              await context.session.reload();
              navigator.pop();
            },
          ),
        ] else if (_key == null) ...[
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(labelText: context.t('password')),
          ),
          const SizedBox(height: 16),
          ActionButton(
            label: context.t('mfaTurnOn'),
            action: () async {
              final result =
                  await context.api.post('/api/v1/account/mfa/setup', {'password': _password.text}) as Json;
              if (mounted) setState(() => _key = result['key'] as String);
            },
          ),
        ] else ...[
          Text(context.t('mfaKey')),
          const SizedBox(height: 12),
          SelectableText(_key!, style: const TextStyle(fontFamily: 'monospace', fontSize: 18)),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _key!));
              context.notify(context.t('copied'));
            },
            child: Text(context.t('openAuthenticator')),
          ),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: context.t('code')),
          ),
          const SizedBox(height: 16),
          ActionButton(
            label: context.t('verify'),
            action: () async {
              final result =
                  await context.api.post('/api/v1/account/mfa/enable', {'code': _code.text.trim()}) as Json;
              if (mounted) setState(() => _recovery = (result['recoveryCodes'] as List).cast<String>());
            },
          ),
        ],
      ],
    ),
  );
}
