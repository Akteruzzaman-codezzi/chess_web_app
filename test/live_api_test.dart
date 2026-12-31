// Checks the app's models and calls against a running API with a THROWAWAY database.
// Skipped unless LIVE_API is set; see README.md.
import 'dart:io';

import 'package:bcf_mobile/api/api_client.dart';
import 'package:bcf_mobile/api/models.dart';
import 'package:bcf_mobile/auth/session.dart';
import 'package:bcf_mobile/logic.dart';
import 'package:bcf_mobile/screens/arbiter/check_in_tab.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final env = Platform.environment;
  final base = env['LIVE_API'];

  test('player and arbiter journeys work against the real API', () async {
    ApiClient client() => ApiClient(Uri.parse(base!), MemoryTokenStore());
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final password = 'Mobile-test-$stamp!';
    String day(int offset) =>
        DateTime.now().toUtc().add(Duration(days: offset)).toIso8601String().substring(0, 10);

    // The official: the seeded administrator of the throwaway database.
    final official = Session(client());
    await official.start('en');
    expect(official.status, SessionStatus.signedOut);
    expect(await official.login(env['LIVE_ADMIN_EMAIL']!, env['LIVE_ADMIN_PASSWORD']!), isNull);
    expect(official.arbiter, isFalse);
    expect(official.player, isNull);
    final admin = official.api;

    final district = ((await admin.get('/api/v1/public/districts') as List).first as Json)['id'];

    Future<(String id, int number)> player(String name, String email) async {
      final created =
          await admin.post('/api/v1/players', {
                'nameEn': '$name $stamp',
                'nameBn': 'রহিম',
                'dateOfBirth': '1990-01-01',
                'gender': 1,
                'districtId': district,
                'email': email,
              })
              as Json;
      final verified = await admin.post('/api/v1/players/${created['id']}/verify') as Json;
      return (created['id'] as String, verified['bcfNumber'] as int);
    }

    final email = 'player$stamp@example.test';
    final (playerId, number) = await player('Rahim', email);
    final (_, rival) = await player('Karim', 'rival$stamp@example.test');

    // The invitation link is written to the development outbox.
    await admin.post('/api/v1/players/$playerId/account');
    String? token;
    for (var i = 0; i < 50 && token == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      for (final file in Directory(env['LIVE_OUTBOX']!).listSync().whereType<File>()) {
        final text = file.readAsStringSync();
        if (!text.contains(email)) continue;
        token = RegExp(r'&token=([^\s"<]+)').firstMatch(text)?.group(1);
      }
    }
    await admin.send(
      'POST',
      '/api/v1/auth/reset-password',
      auth: false,
      body: {'email': email, 'token': Uri.decodeComponent(token!), 'newPassword': password},
    );

    final tournament =
        await admin.post('/api/v1/tournaments', {
              'nameEn': 'Mobile Open $stamp',
              'nameBn': 'মোবাইল ওপেন',
              'districtId': district,
              'venue': 'Dhaka',
              'startDate': day(5),
              'endDate': day(7),
              'registrationDeadline': day(3),
              'rounds': 3,
              'capacity': 10,
              'entryFee': 100,
            })
            as Json;
    final id = tournament['id'] as String;
    for (final move in ['submit', 'approve', 'publish']) {
      await admin.post('/api/v1/tournaments/$id/$move', {'reason': null});
    }
    final tier =
        await admin.post('/api/v1/membership/tiers', {
              'nameEn': 'Player $stamp',
              'nameBn': 'খেলোয়াড়',
              'fee': 500,
              'months': 12,
              'isActive': true,
            })
            as Json;

    // The player.
    final mine = Session(client());
    await mine.start('bn');
    expect(await mine.login(email, password), isNull);
    expect(mine.player!.bcfNumber, number);
    expect(mine.arbiter, isFalse);
    final me = mine.api;

    var (memberships, _) = await mine.memberships();
    expect(memberships.tiers.map((t) => t.id), contains(tier['id']));
    await me.post('/api/v1/me/memberships', {
      'tierId': tier['id'],
      'paymentMethod': 2,
      'paymentReference': 'M$stamp',
    });
    (memberships, _) = await mine.memberships();
    expect(memberships.history.first.status, 'Pending');
    final pending = await admin.get('/api/v1/memberships', {'search': 'M$stamp'}) as Json;
    final membershipId = ((pending['items'] as List).first as Json)['id'];
    await admin.post('/api/v1/memberships/$membershipId/approve', {'reason': null});
    (memberships, _) = await mine.memberships();
    expect(memberships.current!.status, 'Active');
    final card = memberships.current!.cardToken!;
    expect(cardTokenFrom('https://bcf.example/en/verify/$card'), card);
    final shown = await me.send('GET', '/api/v1/public/membership/cards/$card', auth: false) as Json;
    expect(shown['bcfNumber'], number);
    expect(shown['status'], 'Active');
    await mine.websiteUrl();

    var events = list(await me.get('/api/v1/me/tournaments'), MyTournament.fromJson);
    expect(events.firstWhere((t) => t.id == id).refusal, isNull);
    await me.post('/api/v1/me/tournaments/$id/entry');
    await me.put('/api/v1/me/tournaments/$id/payment', {'paymentMethod': 2, 'paymentReference': 'T$stamp'});
    events = list(await me.get('/api/v1/me/tournaments'), MyTournament.fromJson);
    final entered = events.firstWhere((t) => t.id == id);
    expect(entered.entered && !entered.paid, isTrue);
    expect(entered.paymentReference, 'T$stamp');
    expect(
      alertsFor(memberships, events, DateTime.now()).map((a) => a.kind),
      contains(AlertKind.startingSoon),
    );

    // The arbiter's day, with the arbiter's own sign-in and no role.
    await admin.post('/api/v1/tournaments/$id/entries', {'bcfNumber': rival});
    final judgeEmail = 'arbiter$stamp@example.test';
    final judge =
        await admin.post('/api/v1/officials', {
              'kind': 1,
              'nameEn': 'Arbiter $stamp',
              'nameBn': 'বিচারক',
              'districtId': district,
              'isActive': true,
            })
            as Json;
    await admin.post('/api/v1/officials/${judge['id']}/login', {'email': judgeEmail});
    await admin.post('/api/v1/tournaments/$id/officials', {'officialId': judge['id'], 'role': 3});
    String? invite;
    for (var i = 0; i < 50 && invite == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      for (final file in Directory(env['LIVE_OUTBOX']!).listSync().whereType<File>()) {
        final text = file.readAsStringSync();
        if (!text.contains(judgeEmail)) continue;
        invite = RegExp(r'&token=([^\s"<]+)').firstMatch(text)?.group(1);
      }
    }
    await admin.send(
      'POST',
      '/api/v1/auth/reset-password',
      auth: false,
      body: {'email': judgeEmail, 'token': Uri.decodeComponent(invite!), 'newPassword': password},
    );
    final desk = Session(client());
    await desk.start('en');
    expect(await desk.login(judgeEmail, password), isNull);
    expect(desk.arbiter, isTrue);
    final arbiter = desk.api;

    Future<OfficialTournament> event() async =>
        OfficialTournament.fromJson(await arbiter.get('/api/v1/me/arbiter/events/$id') as Json);
    for (final entry in (await event()).playing) {
      await setCheckedIn(arbiter, id, entry.id, true);
    }
    expect((await event()).playing.every((e) => e.checkedIn), isTrue);

    await admin.post('/api/v1/tournaments/$id/rounds/1/pair');
    final paired = (await event()).games;
    expect(paired.single.result, Result.pending);
    await arbiter.put('/api/v1/me/arbiter/events/$id/rounds/1/boards/1', {
      'result': Result.draw,
      'expected': Result.pending,
    });
    expect((await event()).games.single.result, Result.draw);

    await arbiter.post('/api/v1/me/arbiter/events/$id/incidents', {
      'bcfNumber': rival,
      'occurredOn': day(0),
      'description': 'Phone rang.',
    });

    // What the public screens read.
    final detail = await me.get('/api/v1/public/tournaments/$id') as Json;
    expect(detail.keys, containsAll(['pairedRounds', 'standings', 'teamStandings', 'entryCount', 'status']));
    final board = (((detail['pairedRounds'] as List).first as Json)['games'] as List).first as Json;
    expect(Result.fromName(board['result'] as String), Result.draw);
    expect(((detail['standings'] as List).first as Json)['player'], containsPair('bcfNumber', isNotNull));
    final found = await me.get('/api/v1/public/tournaments', {'page': '1', 'search': '$stamp'}) as Json;
    expect(found['total'], 1);
    expect((await me.get('/api/v1/public/players/$number') as Json)['tournaments'], isNotEmpty);
    expect(
      (await me.get('/api/v1/public/ratings/players/$number') as Json).keys,
      containsAll(['current', 'history']),
    );
    await me.send(
      'POST',
      '/api/v1/public/inquiries',
      auth: false,
      body: {
        'name': 'Test',
        'email': email,
        'phone': '',
        'kind': 'Membership',
        'subject': 'Test',
        'message': 'Test',
      },
    );
    final setup = await me.post('/api/v1/account/mfa/setup', {'password': password}) as Json;
    expect(setup['key'], isNotEmpty);

    // A later launch signs in again from the stored refresh token.
    final again = Session(ApiClient(Uri.parse(base!), me.store));
    await again.start('en');
    expect(again.status, SessionStatus.signedIn);
    await again.logout();
    expect(await again.api.refresh(), isFalse);
  }, skip: base == null ? 'LIVE_API is not set' : false);
}
