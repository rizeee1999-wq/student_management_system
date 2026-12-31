import 'package:student_management_system/utils/exceptions.dart';
import 'package:student_management_system/utils/validators.dart';
import 'package:test/test.dart';

void main() {
  group('Validators', () {
    test('requireNonEmpty trims and rejects blank values', () {
      expect(Validators.requireNonEmpty('  Hello  ', 'Field'), 'Hello');
      expect(
        () => Validators.requireNonEmpty('   ', 'Field'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('validateEmail accepts valid emails and rejects invalid ones', () {
      expect(
        Validators.validateEmail('  User.Name+1@School.EDU '),
        'user.name+1@school.edu',
      );
      expect(
        () => Validators.validateEmail('missing-at.com'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => Validators.validateEmail('a@b'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('validateDate enforces YYYY-MM-DD and real calendar dates', () {
      expect(Validators.validateDate('2026-09-15'), '2026-09-15');
      expect(
        () => Validators.validateDate('2026-02-30'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => Validators.validateDate('15-09-2026'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('parseIntInRange and parseDoubleInRange reject invalid input', () {
      expect(
        Validators.parseIntInRange('3', fieldName: 'Choice', min: 0, max: 5),
        3,
      );
      expect(
        () => Validators.parseIntInRange('abc', fieldName: 'Choice', min: 0, max: 5),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => Validators.parseIntInRange('9', fieldName: 'Choice', min: 0, max: 5),
        throwsA(isA<ValidationException>()),
      );
      expect(
        Validators.parseDoubleInRange('87.5', fieldName: 'Score', min: 0, max: 100),
        87.5,
      );
      expect(
        () => Validators.parseDoubleInRange('101', fieldName: 'Score', min: 0, max: 100),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
