import 'package:bcf_mobile/api/models.dart';
import 'package:bcf_mobile/config.dart';
import 'package:bcf_mobile/l10n/messages.dart';
import 'package:bcf_mobile/logic.dart';
import 'package:flutter_test/flutter_test.dart';

const token = '0123456789abcdef0123456789abcdef';

Game game(int board, {int result = 0, String white = 'w', String black = 'b'}) =>
    Game(round: 1, board: board, white: '$white$board', black: '$black$board', result: result);

MyTournament tournament({
  bool entered = false,
  num fee = 0,
  String? refusal,
  int start = 30,
  int close = 20,
}) {
  String day(int offset) => DateTime.utc(2026, 1, 1).add(Duration(days: offset)).toIso8601String();
  return MyTournament.fromJson({
    'id': 't',
    'nameEn': 'Open',
    'nameBn': 'ওপেন',
    'venue': 'Dhaka',
    'startDate': day(start),
    'endDate': day(start + 2),
    'registrationDeadline': day(close),
    'entered': entered,
    'canWithdraw': entered,
    'refusal': refusal,
    'full': false,
    'entryFee': fee,
    'waitlisted': false,
    'paymentReference': null,
    'paid': false,
  });
}

Memberships memberships(List<(String status, String? ends)> history) => Memberships.fromJson({
  'tiers': <Object>[],
  'history': [
    for (final (status, ends) in history)
      {
        'tierEn': 'Player',
        'tierBn': 'খেলোয়াড়',
        'status': status,
        'fee': 0,
        'startsOn': null,
        'endsOn': ends,
        'statusReason': null,
        'cardToken': ends == null ? null : token,
      },
  ],
});

void main() {
  test('a card QR is read as a bare code or as the website link, and nothing else', () {
    expect(cardTokenFrom(token), token);
    expect(cardTokenFrom(' https://bcf.example/bn/verify/$token '), token);
    expect(cardTokenFrom('https://bcf.example/en/news/$token'), isNull);
    expect(cardTokenFrom('https://bcf.example/en/verify/../../x'), isNull);
    expect(cardTokenFrom('12345'), isNull);
  });

  test('saving a round keeps a result another arbiter entered meanwhile', () {
    final shown = [game(1), game(2)];
    final latest = [game(1), game(2, result: Result.draw)];
    final merged = mergeRound(shown, latest, {1: Result.whiteWins})!;
    expect(merged.map((g) => g.result), [Result.whiteWins, Result.draw]);
  });

  test('saving stops when the same board or the pairings changed', () {
    final shown = [game(1), game(2)];
    expect(mergeRound(shown, [game(1, result: Result.draw), game(2)], {1: Result.whiteWins}), isNull);
    expect(mergeRound(shown, [game(1, white: 'x'), game(2)], {2: Result.whiteWins}), isNull);
    expect(mergeRound(shown, [game(1)], {1: Result.whiteWins}), isNull);
  });

  test('alerts come from membership and entry data', () {
    final now = DateTime(2026, 1, 1, 23);
    List<AlertKind> kinds(Memberships? m, [List<MyTournament> t = const []]) => [
      for (final a in alertsFor(m, t, now)) a.kind,
    ];

    expect(kinds(memberships([])), [AlertKind.noMembership]);
    expect(kinds(memberships([('Active', '2026-01-11')])), [AlertKind.membershipExpiring]);
    expect(kinds(memberships([('Active', '2026-12-31')])), isEmpty);
    expect(kinds(memberships([('Pending', null)])), [AlertKind.membershipPending]);
    expect(kinds(memberships([('Expired', '2025-12-31')])), [AlertKind.membershipExpired]);
    expect(kinds(null, [tournament(entered: true, fee: 500, start: 3)]), [
      AlertKind.feeUnpaid,
      AlertKind.startingSoon,
    ]);
    expect(kinds(null, [tournament(close: 2)]), [AlertKind.closingSoon]);
    expect(kinds(null, [tournament(close: 2, refusal: 'Age')]), isEmpty);
    expect(alertsFor(null, [tournament(close: 2)], now).single.days, 2);
  });

  test('every message exists in both languages with the same placeholders', () {
    expect(bnMessages.keys.toSet(), enMessages.keys.toSet());
    final holes = RegExp(r'\{\w+\}');
    for (final key in enMessages.keys) {
      expect(bnMessages[key], isNotEmpty, reason: key);
      expect(
        holes.allMatches(bnMessages[key]!).map((m) => m[0]).toSet(),
        holes.allMatches(enMessages[key]!).map((m) => m[0]).toSet(),
        reason: key,
      );
    }
  });

  test('a release build only accepts an https API address', () {
    expect(AppConfig.parse('', release: false), isNull);
    expect(AppConfig.parse('http://10.0.2.2:5082/', release: false).toString(), 'http://10.0.2.2:5082');
    expect(AppConfig.parse('http://api.example', release: true), isNull);
    expect(AppConfig.parse('https://api.example', release: true), isNotNull);
  });

  test('checking in sends the payment fields back unchanged', () {
    final entry = Entry.fromJson({
      'id': 'e',
      'bcfNumber': 7,
      'nameEn': 'A',
      'waitlisted': false,
      'rating': 1500,
      'paymentMethod': 2,
      'paymentReference': 'TX1',
      'paid': true,
      'checkedIn': false,
    });
    expect(entry.update(checkedIn: true), {
      'rating': 1500,
      'paymentMethod': 2,
      'paymentReference': 'TX1',
      'paid': true,
      'checkedIn': true,
    });
  });
}
