import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Auth via Supabase: email/password, phone-as-ID+password (no SMS),
/// Google OAuth, and guest anonymous (72h).
class AuthService {
  AuthService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const registeredRetentionDays = 100;
  static const guestRetentionHours = 72;
  static const phoneEmailDomain = 'phone.users.pickngo.local';

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;

  bool get isGuest {
    final user = currentUser;
    if (user == null) return false;
    final meta = user.userMetadata ?? const {};
    if (meta['is_guest'] == true) return true;
    if (user.isAnonymous) {
      final provider = meta['auth_provider']?.toString();
      return provider == null || provider == 'guest';
    }
    return false;
  }

  String? get displayName {
    final meta = currentUser?.userMetadata;
    final nick = meta?['nickname']?.toString();
    if (nick != null && nick.isNotEmpty) return nick;
    return loginId;
  }

  String? get guestNickname => isGuest ? displayName : null;

  String? get loginId {
    final meta = currentUser?.userMetadata;
    final emailId = meta?['display_email']?.toString();
    if (emailId != null && emailId.isNotEmpty) return emailId;
    final phoneId = meta?['display_phone']?.toString();
    if (phoneId != null && phoneId.isNotEmpty) return phoneId;
    final nick = meta?['nickname']?.toString();
    if (nick != null && nick.isNotEmpty) return nick;
    final email = currentUser?.email;
    if (email != null && !email.endsWith('@$phoneEmailDomain')) return email;
    return null;
  }

  String get authProviderLabel {
    final meta = currentUser?.userMetadata;
    final fromMeta = meta?['auth_provider']?.toString();
    if (fromMeta != null && fromMeta.isNotEmpty) return fromMeta;
    if (isGuest) return 'guest';
    final providers = currentUser?.appMetadata['providers'];
    if (providers is List && providers.contains('google')) return 'google';
    return 'email';
  }

  /// Guest: nickname required. Data purged after 72 hours.
  Future<AuthResponse> signInAsGuest({
    required String nickname,
    required String localeCode,
  }) async {
    final trimmed = nickname.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Guest nickname is required');
    }
    late final AuthResponse response;
    try {
      response = await _client.auth.signInAnonymously(
        data: {
          'nickname': trimmed,
          'preferred_locale': localeCode,
          'is_guest': true,
          'auth_provider': 'guest',
        },
      );
    } on AuthException catch (e) {
      if (_isAnonymousDisabled(e)) {
        throw StateError(
          'ANONYMOUS_DISABLED: Enable Anonymous sign-ins in Supabase Dashboard '
          '(Authentication → Providers → Anonymous), then retry Guest login.',
        );
      }
      rethrow;
    }
    await _upsertAppUser(
      userId: _requireUserId(response),
      authProvider: 'guest',
      identifier: trimmed,
      nickname: trimmed,
      localeCode: localeCode,
      isGuest: true,
      retention: const Duration(hours: guestRetentionHours),
    );
    return response;
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String localeCode,
  }) async {
    final trimmed = email.trim().toLowerCase();
    _validateEmail(trimmed);
    _validatePassword(password);

    final response = await _client.auth.signUp(
      email: trimmed,
      password: password,
      data: {
        'display_email': trimmed,
        'preferred_locale': localeCode,
        'is_guest': false,
        'auth_provider': 'email',
        'nickname': trimmed.split('@').first,
      },
    );
    // Email confirmation must be OFF in Supabase Auth settings.
    if (response.session == null) {
      throw StateError(
        'EMAIL_CONFIRM_REQUIRED: Disable "Confirm email" in Supabase '
        '(Authentication → Providers → Email) so signup returns a session.',
      );
    }
    await _upsertAppUser(
      userId: _requireUserId(response),
      authProvider: 'email',
      identifier: trimmed,
      nickname: trimmed.split('@').first,
      localeCode: localeCode,
      isGuest: false,
      retention: const Duration(days: registeredRetentionDays),
    );
    return response;
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
    required String localeCode,
  }) async {
    final trimmed = email.trim().toLowerCase();
    _validateEmail(trimmed);
    final response = await _client.auth.signInWithPassword(
      email: trimmed,
      password: password,
    );
    await _upsertAppUser(
      userId: _requireUserId(response),
      authProvider: 'email',
      identifier: trimmed,
      nickname: trimmed.split('@').first,
      localeCode: localeCode,
      isGuest: false,
      retention: const Duration(days: registeredRetentionDays),
    );
    return response;
  }

  Future<AuthResponse> signUpWithPhone({
    required String countryCode,
    required String phoneLocal,
    required String password,
    required String localeCode,
  }) async {
    final e164 = normalizePhoneE164(countryCode, phoneLocal);
    final display = formatDisplayPhone(e164);
    final syntheticEmail = phoneSyntheticEmail(e164);
    _validatePassword(password);

    final response = await _client.auth.signUp(
      email: syntheticEmail,
      password: password,
      data: {
        'display_phone': display,
        'phone_e164': e164,
        'preferred_locale': localeCode,
        'is_guest': false,
        'auth_provider': 'phone',
        'nickname': display,
      },
    );
    if (response.session == null) {
      throw StateError(
        'EMAIL_CONFIRM_REQUIRED: Disable "Confirm email" in Supabase '
        '(Authentication → Providers → Email) so signup returns a session.',
      );
    }
    await _upsertAppUser(
      userId: _requireUserId(response),
      authProvider: 'phone',
      identifier: e164,
      nickname: display,
      localeCode: localeCode,
      isGuest: false,
      retention: const Duration(days: registeredRetentionDays),
    );
    return response;
  }

  Future<AuthResponse> signInWithPhone({
    required String countryCode,
    required String phoneLocal,
    required String password,
    required String localeCode,
  }) async {
    final e164 = normalizePhoneE164(countryCode, phoneLocal);
    final display = formatDisplayPhone(e164);
    final syntheticEmail = phoneSyntheticEmail(e164);
    final response = await _client.auth.signInWithPassword(
      email: syntheticEmail,
      password: password,
    );
    await _upsertAppUser(
      userId: _requireUserId(response),
      authProvider: 'phone',
      identifier: e164,
      nickname: display,
      localeCode: localeCode,
      isGuest: false,
      retention: const Duration(days: registeredRetentionDays),
    );
    return response;
  }

  /// Google OAuth — requires Dashboard Google provider + redirect URLs.
  /// On web this navigates away; session is restored on return.
  Future<void> signInWithGoogle({required String localeCode}) async {
    // Use the current origin (Vercel or localhost) so Supabase Redirect URLs match.
    final redirectTo = Uri.base.origin;
    final launched = await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
      // Web must full-page redirect; avoid popup launch modes that look "dead".
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      queryParams: const {
        'access_type': 'online',
        'prompt': 'select_account',
      },
    );
    if (!launched) {
      throw StateError('Google sign-in could not be started');
    }
    // Web redirects immediately; native may return with a session.
    if (currentSession != null) {
      await ensureAppUserRow(localeCode: localeCode);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _validatePassword(newPassword);
    final user = currentUser;
    if (user == null) throw StateError('Not signed in');
    if (isGuest) {
      throw StateError('Guest accounts cannot change password');
    }

    final email = user.email;
    if (email == null || email.isEmpty) {
      throw StateError('Password change requires an email-backed account');
    }

    await _client.auth.signInWithPassword(
      email: email,
      password: currentPassword,
    );
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<void> ensureAppUserRow({required String localeCode}) async {
    final user = currentUser;
    if (user == null) return;
    final meta = user.userMetadata ?? const {};
    final provider = meta['auth_provider']?.toString() ??
        (user.isAnonymous ? 'guest' : authProviderLabel);
    final isGuestUser = meta['is_guest'] == true || provider == 'guest';
    await _upsertAppUser(
      userId: user.id,
      authProvider: provider == 'email_id'
          ? 'email'
          : provider == 'phone_id'
              ? 'phone'
              : provider,
      identifier: loginId,
      nickname: displayName,
      localeCode: localeCode,
      isGuest: isGuestUser,
      retention: isGuestUser
          ? const Duration(hours: guestRetentionHours)
          : const Duration(days: registeredRetentionDays),
    );
  }

  static String phoneSyntheticEmail(String e164) {
    final digits = e164.replaceAll(RegExp(r'[^\d]'), '');
    return '$digits@$phoneEmailDomain';
  }

  /// Accepts country like "+82" / "82" and local like "10-1234-5678" / "010 1234 5678".
  static String normalizePhoneE164(String countryCode, String phoneLocal) {
    var cc = countryCode.trim();
    if (cc.isEmpty) cc = '+82';
    if (!cc.startsWith('+')) cc = '+$cc';
    cc = '+${cc.substring(1).replaceAll(RegExp(r'\D'), '')}';
    if (cc.length < 2) {
      throw ArgumentError('Valid country code is required');
    }

    var local = phoneLocal.replaceAll(RegExp(r'[\s\-]'), '');
    local = local.replaceAll(RegExp(r'\D'), '');
    if (local.startsWith('0')) {
      local = local.substring(1);
    }
    if (local.length < 8) {
      throw ArgumentError('Valid mobile number is required');
    }
    return '$cc$local';
  }

  static String formatDisplayPhone(String e164) {
    if (e164.startsWith('+')) return e164;
    return '+$e164';
  }

  Future<void> _upsertAppUser({
    required String userId,
    required String authProvider,
    required String localeCode,
    required bool isGuest,
    required Duration retention,
    String? identifier,
    String? nickname,
  }) async {
    final now = DateTime.now().toUtc();
    final expiresAt = now.add(retention);
    await _client.from('app_users').upsert({
      'id': userId,
      'auth_provider': authProvider,
      'identifier': identifier,
      'nickname': nickname,
      'preferred_locale': localeCode,
      'is_guest': isGuest,
      'expires_at': expiresAt.toIso8601String(),
      'last_active_at': now.toIso8601String(),
    });
  }

  String _requireUserId(AuthResponse response) {
    final userId = response.user?.id ?? response.session?.user.id;
    if (userId == null) {
      throw StateError('Auth did not return a user id');
    }
    return userId;
  }

  void _validateEmail(String email) {
    if (email.isEmpty || !email.contains('@') || email.endsWith('.')) {
      throw ArgumentError('Valid email ID is required');
    }
  }

  void _validatePassword(String password) {
    if (password.length < 6) {
      throw ArgumentError('Password must be at least 6 characters');
    }
  }

  bool _isAnonymousDisabled(AuthException e) {
    final code = e.code?.toLowerCase() ?? '';
    final message = e.message.toLowerCase();
    return code.contains('anonymous') ||
        message.contains('anonymous') ||
        message.contains('disabled');
  }
}
