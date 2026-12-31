import 'package:bcf_mobile/auth/session.dart';
import 'package:bcf_mobile/main.dart';
import 'package:bcf_mobile/screens/live_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'fake_api.dart';

void main() {
  setUpAll(initializeDateFormatting);

  testWidgets('a live round follows new moves without being asked', (tester) async {
    var pgn = '[White "Rahim"]\n[Black "Karim"]\n\n1. e4 *';
    tester.view
      ..physicalSize = const Size(400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = Session(
      fakeApi(
        (r) => switch (r.url.path) {
          '/api/v1/public/tournaments/t1/live/2' => {'nameEn': 'Dhaka Open', 'pgn': pgn},
          _ => Reply(401),
        },
      ),
    );
    await tester.pumpWidget(BcfApp(session: session));
    await session.start('en');
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
      MaterialPageRoute<void>(builder: (_) => const LiveRoundScreen('t1', 2)),
    );
    await tester.pumpAndSettle();
    expect(find.text('1. e4'), findsOneWidget);

    pgn = '[White "Rahim"]\n[Black "Karim"]\n\n1. e4 e5 *';
    await tester.pump(liveRefresh);
    await tester.pumpAndSettle();
    expect(find.text('1. e4 e5'), findsOneWidget);
    expect(find.byType(ChessBoard), findsOneWidget);
  });
}
