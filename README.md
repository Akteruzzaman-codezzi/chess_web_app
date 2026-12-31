# BCF mobile app

One Flutter app for players and arbiters. What it shows depends on the signed-in account:

| Account | Tabs |
| --- | --- |
| Linked to a player record | Home (ID card, alerts), Tournaments, Membership, Profile |
| Has `Tournament.View` plus `Tournament.Register` or `Tournament.Result.Edit` | My duties, Tournaments, Profile |
| Both | All of them |
| Signed out | Sign in, password reset, registration request, published tournaments |

Live games (the signal icon in the top bar) replay the published PGN and ask for new moves every 10 seconds.

English and Bangla. English is the default, as on the website and portal; a phone set to Bangla starts in Bangla.
Colours come from `bcf-design-tokens/src/tokens.css` and the logo is the website's favicon.

## Tools

Flutter 3.29.0 (Dart 3.7), JDK 17, Android SDK platform 34/35, NDK 27.0.12077973.

`mobile_scanner` is held at 6.0.2 and `flutter_secure_storage` at 9.x: later releases need Android SDK 36 and a
newer Flutter/Gradle toolchain.

## Run

The API address is fixed at build time. There is no default, so a build without it only says so.
Release builds accept `https` only.

```bash
flutter pub get
```

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080
```

`10.0.2.2` is the development computer as seen from the Android emulator. For a phone on a cable, run
`adb reverse tcp:5080 tcp:5080` and use `http://localhost:5080`.

```bash
flutter build apk --debug --dart-define=API_BASE_URL=https://api.example.org
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

## Check

```bash
flutter analyze
```

```bash
flutter test
```

`test/live_api_test.dart` walks a player and an arbiter through the real API. It **creates and changes data**, so
run it only against a throwaway database. It is skipped unless `LIVE_API` is set, and also needs
`LIVE_ADMIN_EMAIL`, `LIVE_ADMIN_PASSWORD` (the seeded administrator) and `LIVE_OUTBOX` (the API's
`Email:OutboxDirectory`). Start the API in Development with `Security:RequireMfaForPrivileged=false`, a raised
`Security:AuthRequestsPerMinute`, `Portal:BaseUrl` set to any address, and no SMTP account.

## Layout

| Path | Holds |
| --- | --- |
| `lib/api` | HTTP client with token renewal, models |
| `lib/auth` | Session, secure storage |
| `lib/screens` | `player/`, `arbiter/`, sign-in, profile |
| `lib/logic.dart` | QR parsing, round merging, alerts |
| `lib/l10n/messages.dart` | Every message in both languages |

## How some things work

- **Tokens.** The app is not a browser client, so the API returns the refresh token in the response body. It is
  kept in the Android Keystore / iOS Keychain; the access token stays in memory. App backup is off.
- **Offline.** The account and ID card are saved on the device and shown without a connection. Signing out
  removes them. Check-in and results need a connection.
- **Alerts.** The API has no notifications. Alerts are worked out on the phone when it is opened; there is no push.
- **Saving results.** The API replaces a whole round. The app re-reads the round first and keeps boards entered by
  others; if the same board or the pairings changed, it asks for the result again.

## Before a store release

Own signing key (release is signed with the debug key), final application id (`bd.org.bcf.app` is a placeholder
choice), store icons for iOS, and a test on real Android and iOS devices. iOS has not been built.
