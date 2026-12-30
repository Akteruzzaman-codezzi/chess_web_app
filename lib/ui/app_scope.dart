import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api/api_client.dart';
import '../auth/session.dart';
import '../l10n/messages.dart';

/// Gives every screen the session and the words in the chosen language.
class AppScope extends InheritedNotifier<Session> {
  const AppScope({super.key, required Session session, required super.child}) : super(notifier: session);

  static Session of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppContext on BuildContext {
  Session get session => AppScope.of(this);
  ApiClient get api => session.api;
  bool get bn => session.language == 'bn';

  String t(String key, [Map<String, Object> values = const {}]) {
    var text = (bn ? bnMessages : enMessages)[key] ?? key;
    for (final entry in values.entries) {
      final value = entry.value;
      text = text.replaceAll('{${entry.key}}', value is int ? number(value) : '$value');
    }
    return text;
  }

  /// The Bangla name where there is one, as the website does.
  String pick(String? english, String? bangla) =>
      (bn && bangla != null && bangla.isNotEmpty ? bangla : english) ?? '';

  String day(DateTime? value) => value == null ? '–' : DateFormat.yMMMd(session.language).format(value);
  String number(num value) => NumberFormat.decimalPattern(session.language).format(value);
  String money(num value) => value == 0 ? t('free') : '৳${number(value)}';

  /// What to tell the user when a call is refused.
  String problem(Object error) {
    if (error is! ApiException) return t('failed');
    return switch (error.status) {
      0 => t('offline'),
      429 => t('tooMany'),
      403 => error.title == 'mfa_required' ? t('mfaNeeded') : t('forbidden'),
      _ => error.detail.isNotEmpty ? error.detail : error.title,
    };
  }

  void notify(String message) =>
      ScaffoldMessenger.of(this)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
}
