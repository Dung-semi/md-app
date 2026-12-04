import 'dart:async';
import 'dart:io';
import 'dart:math';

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

  /// True for a "Dùng thử" (anonymous) account.
  bool get isGuest => _client.auth.currentUser?.isAnonymous ?? false;

  /// "Dùng thử": a fresh anonymous account with a generated username
  /// (SPEC 6.1). Retries a few times if the username is taken.
  Future<void> signInAsGuest() async {
    final rnd = Random.secure();
    for (var attempt = 0; ; attempt++) {
      final digits = rnd.nextInt(1000000).toString().padLeft(6, '0');
      try {
        await _client.auth.signInAnonymously(
          data: {
            'username': '${Validators.guestPrefix}$digits',
            'display_name': S.guestName,
          },
        );
        return;
      } on AuthException catch (e) {
        final mapped = mapError(e, duringSignup: true);
        // Profile trigger rejected the name (taken): try another one.
        if (mapped.message != S.errSignupFailed || attempt >= 2) throw mapped;
      } catch (e) {
        throw mapError(e);
      }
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
        case 'anonymous_provider_disabled':
          return const AppException(S.errGuestDisabled);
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
