import 'dart:convert';

import 'package:bcf_mobile/auth/session.dart';
import 'package:bcf_mobile/main.dart';
import 'package:bcf_mobile/screens/auth_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'fake_api.dart';

const token = '0123456789abcdef0123456789abcdef';

Map<String, Object?> me(List<String> permissions) => {
  'email': 'someone@example.com',
  'displayName': 'Someone',
  'mfaEnabled': false,
  'mfaRequired': false,
  'grants': [
    for (final p in permissions)
      {
        'permission': p,
        'scope': {'type': 1, 'scopeId': null},
      },
  ],
};

const entry = {
  'id': 'e1',
  'bcfNumber': 7,
  'nameEn': 'Rahim',
  'waitlisted': false,
  'rating': 1500,
  'paymentMethod': 2,
  'paymentReference': 'TX1',
  'paid': true,
  'checkedIn': false,
};

Object? server(http.Request r, {required bool player, List<String> permissions = const []}) {
  return switch (r.url.path) {
    '/api/v1/auth/login' || '/api/v1/auth/refresh' => {'accessToken': 'a', 'refreshToken': 'r'},
    '/api/v1/auth/me' => me(permissions),
    '/api/v1/me/player' =>
      player ? {'bcfNumber': 7, 'nameEn': 'Rahim', 'nameBn': 'রহিম', 'status': 'Verified'} : null,
    '/api/v1/me/memberships' => {
      'tiers': <Object>[],
      'history': [
        {
          'tierEn': 'Player',
          'tierBn': 'খেলোয়াড়',
          'status': 'Active',
          'fee': 500,
          'startsOn': '2026-01-01',
          'endsOn': '2099-01-01',
          'statusReason': null,
          'cardToken': token,
        },
      ],
    },
    '/api/v1/me/tournaments' => <Object>[],
    '/api/v1/public/site' => {'websiteUrl': 'https://bcf.example/'},
    '/api/v1/tournaments' => {
      'items': [
        {'id': 't1', 'nameEn': 'Dhaka Open', 'startDate': '2026-12-30', 'entryCount': 1, 'capacity': 40},
      ],
      'total': 1,
    },
    '/api/v1/tournaments/t1' => {
      'status': 'Published',
      'tournament': {
        'nameEn': 'Dhaka Open',
        'nameBn': 'ঢাকা ওপেন',
        'venue': 'Dhaka',
        'rounds': 5,
        'startDate': '2026-12-30',
      },
      'entries': [entry],
    },
    '/api/v1/tournaments/t1/entries/e1' => null,
    '/api/v1/tournaments/t1/games' => <Object>[],
    _ => Reply(404),
  };
}

Future<void> pumpApp(WidgetTester tester, Session session) async {
  tester.view
    ..physicalSize = const Size(400, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(BcfApp(session: session));
  await session.start('en');
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(initializeDateFormatting);

  testWidgets('sign-in validates and switches to Bangla', (tester) async {
    await pumpApp(tester, Session(fakeApi((r) => Reply(401))));
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    await tester.tap(find.text('বাংলা'));
    await tester.pumpAndSettle();
    expect(find.text('সাইন ইন'), findsOneWidget);
  });

  testWidgets('a player signs in and sees the ID card with its QR', (tester) async {
    final session = Session(fakeApi((r) => server(r, player: true)));
    await pumpApp(tester, session);
    await tester.enterText(find.byType(TextFormField).at(0), 'someone@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'test-only-password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('BCF ID  7'), findsOneWidget);
    expect(find.text('No alerts.'), findsOneWidget);
    expect(find.text('Membership'), findsOneWidget);
    expect(find.text('My duties'), findsNothing);
  });

  testWidgets('an arbiter checks a player in without touching the payment', (tester) async {
    final log = <http.Request>[];
    final api = fakeApi(
      (r) => server(r, player: false, permissions: ['Tournament.View', 'Tournament.Register']),
      log: log,
    );
    await api.store.write('refreshToken', 'r');
    await pumpApp(tester, Session(api));

    await tester.tap(find.text('Dhaka Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    final sent = log.singleWhere((r) => r.method == 'PUT');
    expect(sent.url.path, '/api/v1/tournaments/t1/entries/e1');
    expect(jsonDecode(sent.body), {
      'rating': 1500,
      'paymentMethod': 2,
      'paymentReference': 'TX1',
      'paid': true,
      'checkedIn': true,
    });

    await tester.tap(find.text('Incidents'));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot file fair-play reports'), findsOneWidget);
  });
}
