import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'api/api_client.dart';
import 'auth/secure_store.dart';
import 'auth/session.dart';
import 'config.dart';
import 'l10n/messages.dart';
import 'screens/auth_screens.dart';
import 'screens/home_shell.dart';
import 'ui/app_scope.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final base = AppConfig.parse(AppConfig.apiBaseUrl, release: kReleaseMode);
  if (base == null) {
    runApp(
      MaterialApp(
        theme: bcfTheme(),
        home: Scaffold(
          body: Center(
            child: Padding(padding: const EdgeInsets.all(24), child: Text(enMessages['notConfigured']!)),
          ),
        ),
      ),
    );
    return;
  }
  final session = Session(ApiClient(base, const SecureTokenStore()));
  runApp(BcfApp(session: session));
  await session.start(PlatformDispatcher.instance.locale.languageCode);
}

class BcfApp extends StatelessWidget {
  const BcfApp({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => AppScope(
    session: session,
    child: ListenableBuilder(
      listenable: session,
      builder:
          (context, _) => MaterialApp(
            // A change of account drops every open screen of the previous one.
            key: ValueKey(session.status == SessionStatus.signedIn),
            title: 'BCF',
            debugShowCheckedModeBanner: false,
            theme: bcfTheme(),
            locale: Locale(session.language),
            supportedLocales: const [Locale('en'), Locale('bn')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: switch (session.status) {
              SessionStatus.starting => const _Splash(),
              SessionStatus.unreachable => const _Unreachable(),
              SessionStatus.signedOut => const LoginScreen(),
              SessionStatus.signedIn => const HomeShell(),
            },
          ),
    ),
  );
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Logo(size: 96)));
}

class _Unreachable extends StatelessWidget {
  const _Unreachable();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Logo(size: 72),
          const SizedBox(height: 16),
          Text(context.t('offline')),
          const SizedBox(height: 16),
          FilledButton(onPressed: context.session.restore, child: Text(context.t('retry'))),
        ],
      ),
    ),
  );
}
