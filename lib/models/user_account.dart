import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';

/// Supported user roles for authentication and role-based menu access.
enum UserRole {
  admin('admin', 'Admin'),
  teacher('teacher', 'Teacher'),
  student('student', 'Student');

  final String value;
  final String displayName;

  const UserRole(this.value, this.displayName);

  static UserRole fromString(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final role in UserRole.values) {
      if (role.value == normalized ||
          role.displayName.toLowerCase() == normalized) {
        return role;
      }
    }
    throw ValidationException(
      'Invalid user role "$raw". Expected: admin, teacher, or student.',
    );
  }
}

/// Represents an authenticated user account and its assigned role.
class UserAccount extends Entity {
  String _username;
  UserRole _role;
  String _displayName;
  String _email;
  String? _linkedPersonId;

  UserAccount({
    required super.id,
    required String username,
    required UserRole role,
    required String displayName,
    required String email,
    String? linkedPersonId,
  })  : _username = Validators.validateUsername(username),
        _role = role,
        _displayName = Validators.requireNonEmpty(displayName, 'Display name'),
        _email = Validators.validateEmail(email),
        _linkedPersonId = linkedPersonId?.trim().isEmpty == true
            ? null
            : linkedPersonId?.trim();

  String get username => _username;
  set username(String value) => _username = Validators.validateUsername(value);

  UserRole get role => _role;
  set role(UserRole value) => _role = value;

  String get displayName => _displayName;
  set displayName(String value) =>
      _displayName = Validators.requireNonEmpty(value, 'Display name');

  String get email => _email;
  set email(String value) => _email = Validators.validateEmail(value);

  String? get linkedPersonId => _linkedPersonId;
  set linkedPersonId(String? value) =>
      _linkedPersonId = value?.trim().isEmpty == true ? null : value?.trim();

  @override
  String get entityType => 'UserAccount';

  @override
  String getSummary() =>
      '@$username ($displayName) - Role: ${role.displayName}';

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'role': role.value,
        'displayName': displayName,
        'email': email,
        if (linkedPersonId != null) 'linkedPersonId': linkedPersonId,
      };

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    try {
      return UserAccount(
        id: Entity.readRequiredString(json, 'id'),
        username: Entity.readRequiredString(json, 'username'),
        role: UserRole.fromString(Entity.readRequiredString(json, 'role')),
        displayName: Entity.readRequiredString(json, 'displayName'),
        email: Entity.readRequiredString(json, 'email'),
        linkedPersonId: Entity.readOptionalString(json, 'linkedPersonId'),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException(
        'Failed to parse UserAccount JSON.',
        details: '$e',
      );
    }
  }
}
