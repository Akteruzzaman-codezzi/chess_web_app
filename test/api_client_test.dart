import 'dart:convert';

import 'package:bcf_mobile/api/api_client.dart';
import 'package:bcf_mobile/auth/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fake_api.dart';

Map<String, String> tokens(String n) => {'accessToken': 'access$n', 'refreshToken': 'refresh$n'};

void main() {
  test('expired access tokens are renewed once for concurrent calls', () async {
    final log = <http.Request>[];
    final store = MemoryTokenStore()..values[ApiClient.refreshKey] = 'refresh1';
    final api = fakeApi(
      (r) {
        if (r.url.path.endsWith('/refresh')) return tokens('2');
        return r.headers['authorization'] == 'Bearer access2' ? {'ok': true} : Reply(401);
      },
      store: store,
      log: log,
    );

    final results = await Future.wait([api.get('/a'), api.get('/b')]);

    expect(results, [
      {'ok': true},
      {'ok': true},
    ]);
    expect(log.where((r) => r.url.path.endsWith('/refresh')), hasLength(1));
    expect(store.values[ApiClient.refreshKey], 'refresh2');
  });

  test('a refused refresh ends the session and forgets the token', () async {
    final store = MemoryTokenStore()..values[ApiClient.refreshKey] = 'old';
    var ended = false;
    final api = fakeApi((r) => Reply(401, {'title': 'Invalid credentials or session'}), store: store)
      ..onSessionEnded = () => ended = true;

    await expectLater(api.get('/a'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(ended, isTrue);
    expect(store.values, isEmpty);
  });

  test('problem responses keep their title and field errors', () async {
    final api = fakeApi(
      (_) => Reply(400, {
        'title': 'One or more validation errors occurred.',
        'errors': {
          'paymentReference': ['Enter the transaction number of the payment.'],
        },
      }),
    );
    await expectLater(
      api.post('/a'),
      throwsA(
        isA<ApiException>().having((e) => e.detail, 'detail', 'Enter the transaction number of the payment.'),
      ),
    );
  });

  test('no connection at start keeps the saved account and card', () async {
    final store =
        MemoryTokenStore()
          ..values[ApiClient.refreshKey] = 'refresh1'
          ..values['account'] = jsonEncode({
            'me': {'email': 'p@example.com', 'displayName': 'P', 'grants': <Object>[]},
            'player': {'bcfNumber': 7, 'nameEn': 'P', 'status': 'Verified'},
          })
          ..values['memberships'] = jsonEncode({'tiers': <Object>[], 'history': <Object>[]});
    final api = ApiClient(
      Uri.parse('http://api.test'),
      store,
      client: MockClient((_) async => throw http.ClientException('down')),
    );
    final session = Session(api);

    await session.start('en');

    expect(session.status, SessionStatus.signedIn);
    expect(session.offline, isTrue);
    expect(session.player!.bcfNumber, 7);
    final (_, offline) = await session.memberships();
    expect(offline, isTrue);
    expect(store.values[ApiClient.refreshKey], 'refresh1');

    await session.logout();
    expect(store.values.keys, isNot(contains('account')));
    expect(store.values.keys, isNot(contains('memberships')));
    expect(store.values.keys, isNot(contains(ApiClient.refreshKey)));
  });
}
