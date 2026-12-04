import 'package:flutter_test/flutter_test.dart';
import 'package:md/core/strings.dart';
import 'package:md/core/utils/validators.dart';
import 'package:md/data/profile_repository.dart';

void main() {
  group('username', () {
    test('accepts valid usernames', () {
      for (final u in ['abc', 'dung_semi', 'user123', 'a_b_c_1234567890xyz']) {
        expect(Validators.username(u), isNull, reason: u);
      }
    });

    test('normalizes case and spaces before checking', () {
      expect(Validators.username('  DungSemi '), isNull);
      expect(Validators.normalizeUsername('  DungSemi '), 'dungsemi');
    });

    test('rejects too short, too long and bad characters', () {
      for (final u in [
        '',
        'ab',
        'a' * 21,
        'dũng',
        'dung.semi',
        'dung semi',
        'dung-semi',
        'dung@x',
      ]) {
        expect(Validators.username(u), S.usernameInvalid, reason: u);
      }
    });

    test('guest prefix is reserved for "Dùng thử" accounts', () {
      expect(Validators.username('khach_123456'), S.usernameReserved);
      expect(Validators.username('Khach_abc'), S.usernameReserved);
      expect(Validators.username('khachsan'), isNull);
    });

    test('20 characters is the maximum', () {
      expect(Validators.username('a' * 20), isNull);
    });
  });

  group('email', () {
    test('accepts normal emails', () {
      expect(Validators.email('a@b.co'), isNull);
      expect(Validators.email(' user.name+x@mail.example.vn '), isNull);
    });
    test('rejects invalid emails', () {
      for (final e in ['', 'abc', 'a@b', 'a b@c.d', '@b.com']) {
        expect(Validators.email(e), S.emailInvalid, reason: e);
      }
    });
  });

  group('password', () {
    test('needs at least 8 characters', () {
      expect(Validators.password('1234567'), S.passwordTooShort);
      expect(Validators.password('12345678'), isNull);
      expect(Validators.password(null), S.passwordTooShort);
    });
  });

  group('display name', () {
    test('is optional and max 40 characters', () {
      expect(Validators.displayName(''), isNull);
      expect(Validators.displayName(null), isNull);
      expect(Validators.displayName('x' * 40), isNull);
      expect(Validators.displayName('x' * 41), S.displayNameTooLong);
    });
  });

  group('Profile', () {
    test('shows display name when set, else username', () {
      const a = Profile(id: '1', username: 'dung', displayName: 'Dũng');
      const b = Profile(id: '2', username: 'dung', displayName: '  ');
      expect(a.shownName, 'Dũng');
      expect(b.shownName, 'dung');
    });

    test('avatar initial is the upper-case first letter', () {
      const a = Profile(id: '1', username: 'dung', displayName: 'ánh');
      const b = Profile(id: '2', username: 'minh');
      expect(a.initial, 'Á');
      expect(b.initial, 'M');
    });
  });
}
