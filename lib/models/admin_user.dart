import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';
import 'person.dart';

/// Represents an institutional administrator with full system access.
class AdminUser extends Person {
  String _adminCode;
  String _department;

  AdminUser({
    required super.id,
    required String adminCode,
    required super.name,
    required super.email,
    required super.phone,
    required String department,
  })  : _adminCode = Validators.validateCode(adminCode, 'Admin code'),
        _department = Validators.requireNonEmpty(department, 'Department');

  String get adminCode => _adminCode;
  set adminCode(String value) =>
      _adminCode = Validators.validateCode(value, 'Admin code');

  String get department => _department;
  set department(String value) =>
      _department = Validators.requireNonEmpty(value, 'Department');

  @override
  String get entityType => 'Admin';

  @override
  String get role => 'Admin';

  @override
  String getSummary() => '[$adminCode] $name | $department (Administrator)';

  @override
  Map<String, String> getDisplayProfile() => {
        ...super.getDisplayProfile(),
        'Admin Code': adminCode,
        'Department': department,
      };

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'adminCode': adminCode,
        'name': name,
        'email': email,
        'phone': phone,
        'department': department,
      };

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    try {
      return AdminUser(
        id: Entity.readRequiredString(json, 'id'),
        adminCode: Entity.readRequiredString(json, 'adminCode'),
        name: Entity.readRequiredString(json, 'name'),
        email: Entity.readRequiredString(json, 'email'),
        phone: Entity.readRequiredString(json, 'phone'),
        department: Entity.readRequiredString(json, 'department'),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException(
        'Failed to parse AdminUser JSON.',
        details: '$e',
      );
    }
  }
}
