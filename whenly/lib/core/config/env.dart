/// App configuration passed in at build time with `--dart-define-from-file`.
///
/// Values live in `env/dev.json` (git-ignored). See `env/example.json`.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
