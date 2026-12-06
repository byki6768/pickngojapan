import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;

  Future<AuthResponse> signInAsGuest({
    required String nickname,
    required String localeCode,
  }) async {
    final trimmed = nickname.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Guest nickname is required');
    }

    AuthResponse response;
    try {
      response = await _client.auth.signInAnonymously();
    } on AuthException {
      // Fallback when anonymous sign-in is disabled in the project.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final email = 'guest+$stamp@users.pickngo.local';
      final password = 'Guest-$stamp-PickNGo!';
      response = await _client.auth.signUp(email: email, password: password);
      if (response.session == null) {
        response = await _client.auth.signInWithPassword(
          email: email,
          password: password,
        );
      }
    }

    final userId = response.user?.id;
    if (userId == null) {
      throw StateError('Guest auth did not return a user id');
    }

    await _client.from('app_users').upsert({
      'id': userId,
      'auth_provider': 'guest',
      'nickname': trimmed,
      'preferred_locale': localeCode,
      'is_guest': true,
      'expires_at': DateTime.now().toUtc().add(const Duration(hours: 72)).toIso8601String(),
    });

    return response;
  }

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() => _client.auth.signOut();
}
