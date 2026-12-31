import '../utils/validators.dart';
import 'entity.dart';

/// Abstract base class representing a person in the educational institution.
///
/// Extended by [Student], [Teacher], and [AdminUser] to demonstrate
/// inheritance, encapsulation, and polymorphic profile rendering.
abstract class Person extends Entity {
  String _name;
  String _email;
  String _phone;

  Person({
    required super.id,
    required String name,
    required String email,
    required String phone,
  })  : _name = Validators.requireNonEmpty(name, 'Name'),
        _email = Validators.validateEmail(email),
        _phone = Validators.validatePhone(phone);

  String get name => _name;
  set name(String value) => _name = Validators.requireNonEmpty(value, 'Name');

  String get email => _email;
  set email(String value) => _email = Validators.validateEmail(value);

  String get phone => _phone;
  set phone(String value) => _phone = Validators.validatePhone(value);

  /// Institutional role name implemented polymorphically by subclasses.
  String get role;

  /// Returns a formatted multi-line profile card map for display.
  Map<String, String> getDisplayProfile() => {
        'ID': id,
        'Role': role,
        'Full Name': name,
        'Email': email,
        'Phone': phone,
      };

  @override
  String getSummary() => '[$role] $name ($email)';
}
