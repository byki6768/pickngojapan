/// Public Supabase connection settings (no secrets in source).
///
/// Copy values into local `.env` / `--dart-define` for anon keys.
class SupabaseConfig {
  static const String projectUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://tkbgiirndrzozjyhszmg.supabase.co',
  );

  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static bool get hasAnonKey => anonKey.isNotEmpty;
}
