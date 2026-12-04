import '../strings.dart';

/// Pure validation helpers (unit tested). Each returns an error message or null.
class Validators {
  const Validators._();

  static final _usernameRe = RegExp(r'^[a-z0-9_]{3,20}$');
  static final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static const passwordMinLength = 8;
  static const displayNameMaxLength = 40;

  /// Lower-cases and trims what the user typed.
  static String normalizeUsername(String input) => input.trim().toLowerCase();

  /// Auto-generated guest usernames start with this (SPEC 6.1).
  static const guestPrefix = 'khach_';

  static String? username(String? input) {
    final v = normalizeUsername(input ?? '');
    if (!_usernameRe.hasMatch(v)) return S.usernameInvalid;
    if (v.startsWith(guestPrefix)) return S.usernameReserved;
    return null;
  }

  static String? email(String? input) {
    final v = (input ?? '').trim();
    return _emailRe.hasMatch(v) ? null : S.emailInvalid;
  }

  static String? password(String? input) {
    return (input ?? '').length >= passwordMinLength
        ? null
        : S.passwordTooShort;
  }

  static String? displayName(String? input) {
    return (input ?? '').trim().length <= displayNameMaxLength
        ? null
        : S.displayNameTooLong;
  }
}
