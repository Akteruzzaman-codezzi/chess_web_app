/// Build-time settings, passed with `--dart-define`. There is deliberately no default host.
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// The address of the API, or null when it is missing or unusable.
  static Uri? parse(String value, {required bool release}) {
    final uri = Uri.tryParse(value.trim().replaceAll(RegExp(r'/+$'), ''));
    if (uri == null || !uri.hasAuthority) return null;
    // Passwords and tokens must not travel unencrypted outside development.
    if (uri.scheme == 'https') return uri;
    return uri.scheme == 'http' && !release ? uri : null;
  }
}
