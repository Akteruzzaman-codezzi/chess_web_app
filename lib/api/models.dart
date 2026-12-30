/// The parts of the API contract the app reads. Numbers for enums follow the server's order.
library;

typedef Json = Map<String, dynamic>;

List<T> list<T>(Object? value, T Function(Json) from) => [
  for (final item in (value as List? ?? const [])) from(item as Json),
];

DateTime? date(Object? value) => value == null ? null : DateTime.parse(value as String);

/// GameResult on the server.
abstract final class Result {
  static const pending = 0, whiteWins = 1, blackWins = 2, draw = 3;
  static const whiteForfeitWin = 4, blackForfeitWin = 5, bothForfeit = 6, bye = 7;

  /// Public endpoints send the name, staff endpoints the number.
  static const names = [
    'Pending',
    'WhiteWins',
    'BlackWins',
    'Draw',
    'WhiteWinsByForfeit',
    'BlackWinsByForfeit',
    'BothForfeit',
    'Bye',
  ];
  static const symbols = ['–', '1 – 0', '0 – 1', '½ – ½', '1 – 0 F', '0 – 1 F', '0 – 0 F', '1'];

  static int fromName(String name) => names.indexOf(name).clamp(0, bye);
}

/// PaymentMethod on the server starts at 1.
const paymentMethods = ['Cash', 'bKash', 'Nagad', 'Rocket', 'Bank'];

class Grant {
  Grant(this.permission, this.scopeType);
  Grant.fromJson(Json j) : this(j['permission'] as String, (j['scope'] as Json)['type'] as int);
  final String permission;
  final int scopeType;
}

class Me {
  Me.fromJson(Json j)
    : email = j['email'] as String? ?? '',
      displayName = j['displayName'] as String? ?? '',
      mfaEnabled = j['mfaEnabled'] as bool? ?? false,
      mfaRequired = j['mfaRequired'] as bool? ?? false,
      grants = list(j['grants'], Grant.fromJson);
  final String email, displayName;
  final bool mfaEnabled, mfaRequired;
  final List<Grant> grants;

  bool can(String permission) => grants.any((g) => g.permission == permission);

  /// Fair play is handled nationally (ScopeType.National is 1).
  bool get canReportIncident => grants.any((g) => g.permission == 'FairPlay.Manage' && g.scopeType == 1);
  bool get canCheckIn => can('Tournament.Register');
  bool get canEnterResults => can('Tournament.Result.Edit');
  bool get isOfficial => can('Tournament.View') && (canCheckIn || canEnterResults);
}

class MyPlayer {
  MyPlayer.fromJson(Json j)
    : bcfNumber = j['bcfNumber'] as int?,
      nameEn = j['nameEn'] as String,
      nameBn = j['nameBn'] as String?,
      status = j['status'] as String;
  final int? bcfNumber;
  final String nameEn, status;
  final String? nameBn;
}

class Membership {
  Membership.fromJson(Json j)
    : tierEn = j['tierEn'] as String,
      tierBn = j['tierBn'] as String,
      status = j['status'] as String,
      fee = j['fee'] as num,
      startsOn = date(j['startsOn']),
      endsOn = date(j['endsOn']),
      statusReason = j['statusReason'] as String?,
      cardToken = j['cardToken'] as String?;
  final String tierEn, tierBn, status;
  final num fee;
  final DateTime? startsOn, endsOn;
  final String? statusReason, cardToken;
}

class Tier {
  Tier.fromJson(Json j)
    : id = j['id'] as String,
      nameEn = j['nameEn'] as String,
      nameBn = j['nameBn'] as String,
      benefitsEn = j['benefitsEn'] as String?,
      benefitsBn = j['benefitsBn'] as String?,
      fee = j['fee'] as num,
      months = j['months'] as int;
  final String id, nameEn, nameBn;
  final String? benefitsEn, benefitsBn;
  final num fee;
  final int months;
}

class Memberships {
  Memberships.fromJson(Json j)
    : tiers = list(j['tiers'], Tier.fromJson),
      history = list(j['history'], Membership.fromJson);
  final List<Tier> tiers;

  /// Newest application first.
  final List<Membership> history;

  /// The paid membership that the card is made from.
  Membership? get current {
    for (final status in const ['Active', 'Upcoming', 'Expired']) {
      for (final m in history) {
        if (m.status == status && m.cardToken != null) return m;
      }
    }
    return null;
  }
}

class MyTournament {
  MyTournament.fromJson(Json j)
    : id = j['id'] as String,
      nameEn = j['nameEn'] as String,
      nameBn = j['nameBn'] as String,
      venue = j['venue'] as String,
      startDate = date(j['startDate'])!,
      endDate = date(j['endDate'])!,
      registrationDeadline = date(j['registrationDeadline'])!,
      entered = j['entered'] as bool,
      canWithdraw = j['canWithdraw'] as bool,
      refusal = j['refusal'] as String?,
      full = j['full'] as bool,
      entryFee = j['entryFee'] as num,
      waitlisted = j['waitlisted'] as bool,
      paymentReference = j['paymentReference'] as String?,
      paid = j['paid'] as bool;
  final String id, nameEn, nameBn, venue;
  final DateTime startDate, endDate, registrationDeadline;
  final bool entered, canWithdraw, full, waitlisted, paid;
  final String? refusal, paymentReference;
  final num entryFee;

  bool get needsPayment => entered && !paid && entryFee > 0 && (paymentReference == null);
}

/// An entry as officials see it.
class Entry {
  Entry.fromJson(Json j)
    : id = j['id'] as String,
      bcfNumber = j['bcfNumber'] as int?,
      nameEn = j['nameEn'] as String,
      waitlisted = j['waitlisted'] as bool,
      rating = j['rating'] as int?,
      paymentMethod = j['paymentMethod'] as int?,
      paymentReference = j['paymentReference'] as String?,
      paid = j['paid'] as bool,
      checkedIn = j['checkedIn'] as bool;
  final String id, nameEn;
  final int? bcfNumber, rating, paymentMethod;
  final String? paymentReference;
  final bool waitlisted, paid, checkedIn;

  /// The update endpoint replaces every field, so the others are sent back unchanged.
  Json update({required bool checkedIn}) => {
    'rating': rating,
    'paymentMethod': paymentMethod,
    'paymentReference': paymentReference,
    'paid': paid,
    'checkedIn': checkedIn,
  };
}

class OfficialTournament {
  OfficialTournament.fromJson(Json j)
    : status = j['status'] as String,
      nameEn = (j['tournament'] as Json)['nameEn'] as String,
      nameBn = (j['tournament'] as Json)['nameBn'] as String,
      venue = (j['tournament'] as Json)['venue'] as String,
      rounds = (j['tournament'] as Json)['rounds'] as int,
      startDate = date((j['tournament'] as Json)['startDate'])!,
      entries = list(j['entries'], Entry.fromJson);
  final String status, nameEn, nameBn, venue;
  final int rounds;
  final DateTime startDate;
  final List<Entry> entries;

  List<Entry> get playing => [
    for (final e in entries)
      if (!e.waitlisted) e,
  ];
}

class Game {
  Game({
    required this.round,
    required this.board,
    required this.white,
    required this.black,
    required this.result,
  });
  Game.fromJson(Json j)
    : round = j['round'] as int,
      board = j['board'] as int,
      white = j['whiteEntryId'] as String,
      black = j['blackEntryId'] as String?,
      result = j['result'] as int;
  final int round, board, result;
  final String white;
  final String? black;

  Game withResult(int value) => Game(round: round, board: board, white: white, black: black, result: value);
  Json toRequest() => {'whiteEntryId': white, 'blackEntryId': black, 'result': result};
}
