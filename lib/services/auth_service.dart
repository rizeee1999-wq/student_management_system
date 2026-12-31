import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/exceptions.dart';
import '../utils/validators.dart';

/// Handles authentication (login/logout), token session lifecycle, and
/// Admin user/role management via `/auth/*` endpoints.
class AuthService {
  final ApiClient _api;

  AuthService(this._api);

  AuthSession get session => _api.session;

  Future<UserAccount> login({
    required String username,
    required String password,
  }) async {
    final cleanUsername = Validators.requireNonEmpty(username, 'Username');
    final cleanPassword = Validators.requireNonEmpty(password, 'Password');

    final data = await _api.postObject(
      '/auth/login',
      body: {
        'username': cleanUsername,
        'password': cleanPassword,
      },
    );

    final token = Entity.readRequiredString(data, 'token');
    final userRaw = data['user'];
    if (userRaw is! Map<String, dynamic>) {
      throw JsonParsingException('Login response missing user object.');
    }

    final user = UserAccount.fromJson(userRaw);
    _api.session.start(token: token, user: user);
    return user;
  }

  Future<void> logout() async {
    if (!_api.session.isAuthenticated) {
      _api.session.clear();
      return;
    }
    try {
      await _api.post('/auth/logout');
    } on AppException {
      // Clear local session even if token already expired or server unreachable.
    } finally {
      _api.session.clear();
    }
  }

  Future<UserAccount> fetchCurrentUser() async {
    final data = await _api.getObject('/auth/me');
    return UserAccount.fromJson(data);
  }

  Future<List<UserAccount>> getAllUsers() async {
    final items = await _api.getList('/auth/users');
    return items.map(UserAccount.fromJson).toList();
  }

  Future<UserAccount> createUser({
    required String username,
    required String password,
    required UserRole role,
    required String displayName,
    required String email,
    String? linkedPersonId,
  }) async {
    final cleanUsername = Validators.validateUsername(username);
    final cleanPassword = Validators.requireNonEmpty(password, 'Password');
    if (cleanPassword.length < 4) {
      throw ValidationException('Password must be at least 4 characters.');
    }
    final cleanName = Validators.requireNonEmpty(displayName, 'Display name');
    final cleanEmail = Validators.validateEmail(email);

    final data = await _api.postObject(
      '/auth/users',
      body: {
        'username': cleanUsername,
        'password': cleanPassword,
        'role': role.value,
        'displayName': cleanName,
        'email': cleanEmail,
        if (linkedPersonId != null && linkedPersonId.trim().isNotEmpty)
          'linkedPersonId': linkedPersonId.trim(),
      },
    );
    return UserAccount.fromJson(data);
  }

  Future<UserAccount> updateUser({
    required String id,
    String? displayName,
    String? email,
    UserRole? role,
    String? linkedPersonId,
    bool updateLinkedPerson = false,
    String? password,
  }) async {
    final cleanId = Validators.requireNonEmpty(id, 'User ID');
    final body = <String, dynamic>{};
    if (displayName != null) {
      body['displayName'] =
          Validators.requireNonEmpty(displayName, 'Display name');
    }
    if (email != null) {
      body['email'] = Validators.validateEmail(email);
    }
    if (role != null) {
      body['role'] = role.value;
    }
    if (updateLinkedPerson) {
      body['linkedPersonId'] =
          linkedPersonId?.trim().isEmpty == true ? null : linkedPersonId?.trim();
    }
    if (password != null && password.trim().isNotEmpty) {
      if (password.trim().length < 4) {
        throw ValidationException('Password must be at least 4 characters.');
      }
      body['password'] = password.trim();
    }

    final data = await _api.putObject('/auth/users/$cleanId', body: body);
    return UserAccount.fromJson(data);
  }

  Future<void> deleteUser(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'User ID');
    await _api.delete('/auth/users/$cleanId');
  }
}
