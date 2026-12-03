import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/strings.dart';
import '../core/utils/validators.dart';

/// Error shown to the user, already translated to Vietnamese.
class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Wraps Supabase Auth so the UI never talks to Supabase directly.
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  Session? get currentSession => _client.auth.currentSession;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<bool> isUsernameAvailable(String username) async {
    try {
      final result = await _client.rpc(
        'is_username_available',
        params: {'p_username': Validators.normalizeUsername(username)},
      );
      return result == true;
    } catch (e) {
      throw mapError(e);
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String username,
    String? displayName,
  }) async {
    final normalized = Validators.normalizeUsername(username);
    if (!await isUsernameAvailable(normalized)) {
      throw const AppException(S.usernameTaken);
    }
    try {
      await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'username': normalized,
          if (displayName != null && displayName.trim().isNotEmpty)
            'display_name': displayName.trim(),
        },
      );
    } catch (e) {
      throw mapError(e, duringSignup: true);
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      throw mapError(e);
    }
  }

  /// Turns Supabase/network errors into friendly Vietnamese messages.
  static AppException mapError(Object e, {bool duringSignup = false}) {
    if (e is AppException) return e;
    if (e is SocketException || e is TimeoutException) {
      return const AppException(S.errNetwork);
    }
    if (e is AuthRetryableFetchException) {
      return const AppException(S.errNetwork);
    }
    if (e is AuthException) {
      switch (e.code) {
        case 'user_already_exists':
        case 'email_exists':
          return const AppException(S.errEmailTaken);
        case 'invalid_credentials':
          return const AppException(S.errWrongCredentials);
        case 'weak_password':
          return const AppException(S.errWeakPassword);
        case 'email_address_invalid':
        case 'validation_failed':
          return const AppException(S.emailInvalid);
        case 'over_request_rate_limit':
        case 'over_email_send_rate_limit':
          return const AppException(S.errTooManyRequests);
      }
      if (e.statusCode == '429') {
        return const AppException(S.errTooManyRequests);
      }
      // The profile trigger failed (usually a username race).
      if (duringSignup) return const AppException(S.errSignupFailed);
    }
    return const AppException(S.errUnknown);
  }
}
