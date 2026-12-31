import 'user_account.dart';

/// Encapsulates the active authentication session and bearer token.
class AuthSession {
  String? _token;
  UserAccount? _currentUser;
  DateTime? _authenticatedAt;

  String? get token => _token;
  UserAccount? get currentUser => _currentUser;
  DateTime? get authenticatedAt => _authenticatedAt;

  bool get isAuthenticated =>
      _token != null && _token!.isNotEmpty && _currentUser != null;

  UserRole? get currentRole => _currentUser?.role;

  void start({required String token, required UserAccount user}) {
    _token = token;
    _currentUser = user;
    _authenticatedAt = DateTime.now();
  }

  void clear() {
    _token = null;
    _currentUser = null;
    _authenticatedAt = null;
  }
}
