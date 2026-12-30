/// Decisions that need no screen, kept apart so they can be tested.
library;

import 'api/models.dart';

/// The card code inside a scanned QR: a bare token or the website's verify link.
String? cardTokenFrom(String scanned) {
  final text = scanned.trim();
  final token = RegExp(r'^[0-9a-f]{32}$');
  if (token.hasMatch(text)) return text;
  final segments = Uri.tryParse(text)?.pathSegments ?? const [];
  if (segments.length >= 2 && segments[segments.length - 2] == 'verify' && token.hasMatch(segments.last)) {
    return segments.last;
  }
  return null;
}

/// Puts the arbiter's changes onto the latest copy of a round.
///
/// Saving replaces the whole round, so another board entered meanwhile must be
/// kept. Returns null when the pairings or one of the changed boards moved.
List<Game>? mergeRound(List<Game> shown, List<Game> latest, Map<int, int> changes) {
  if (shown.length != latest.length) return null;
  final merged = <Game>[];
  for (var i = 0; i < latest.length; i++) {
    final before = shown[i], now = latest[i];
    if (before.board != now.board || before.white != now.white || before.black != now.black) return null;
    final change = changes[now.board];
    if (change != null && now.result != before.result && now.result != change) return null;
    merged.add(change == null ? now : now.withResult(change));
  }
  return merged;
}

enum AlertKind {
  noMembership,
  membershipPending,
  membershipRejected,
  membershipExpiring,
  membershipExpired,
  feeUnpaid,
  waitlisted,
  closingSoon,
  startingSoon,
}

class Alert {
  Alert(this.kind, {this.days, this.tournament});
  final AlertKind kind;
  final int? days;
  final MyTournament? tournament;
}

/// The API sends no notifications, so these are worked out from what it does send.
List<Alert> alertsFor(Memberships? memberships, List<MyTournament> tournaments, DateTime now) {
  final today = DateTime.utc(now.year, now.month, now.day);
  int daysTo(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(today).inDays;
  final alerts = <Alert>[];

  if (memberships != null) {
    final history = memberships.history;
    final current = memberships.current;
    if (history.any((m) => m.status == 'Pending')) {
      alerts.add(Alert(AlertKind.membershipPending));
    } else if (history.isNotEmpty && history.first.status == 'Rejected') {
      alerts.add(Alert(AlertKind.membershipRejected));
    } else if (current == null) {
      alerts.add(Alert(AlertKind.noMembership));
    } else if (current.status == 'Expired') {
      alerts.add(Alert(AlertKind.membershipExpired));
    } else if (current.status == 'Active' && current.endsOn != null && daysTo(current.endsOn!) <= 30) {
      alerts.add(Alert(AlertKind.membershipExpiring, days: daysTo(current.endsOn!)));
    }
  }

  for (final t in tournaments) {
    if (t.entered && daysTo(t.endDate) < 0) continue;
    if (t.needsPayment) alerts.add(Alert(AlertKind.feeUnpaid, tournament: t));
    if (t.waitlisted) alerts.add(Alert(AlertKind.waitlisted, tournament: t));
    final start = daysTo(t.startDate), close = daysTo(t.registrationDeadline);
    if (t.entered && start >= 0 && start <= 7) {
      alerts.add(Alert(AlertKind.startingSoon, days: start, tournament: t));
    }
    if (!t.entered && t.refusal == null && close >= 0 && close <= 7) {
      alerts.add(Alert(AlertKind.closingSoon, days: close, tournament: t));
    }
  }
  return alerts;
}
