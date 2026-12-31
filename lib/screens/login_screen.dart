import '../models/models.dart';
import 'menu_screen.dart';
import 'role_dashboards.dart';

/// Entry authentication screen handling login, API connectivity checks,
/// and polymorphic role-based menu dispatch.
class LoginScreen extends MenuScreen {
  LoginScreen(super.context);

  @override
  String get screenTitle => 'Student Information Management System';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(
        screenTitle,
        const [
          'Login',
          'Check REST API Connection',
          'View Demo Credentials',
        ],
        subtitle: 'REST API Server: ${context.apiClient.config.baseUrl}',
      );

      final choice = io.readMenuChoice(0, 3, prompt: 'Select option (0 to Exit)');
      if (choice == 0) {
        io.printInfo('Goodbye!');
        return;
      }

      switch (choice) {
        case 1:
          await runGuarded(_handleLogin);
        case 2:
          await runGuarded(_checkHealth);
          io.pause();
        case 3:
          _printDemoCredentials();
          io.pause();
      }
    }
  }

  Future<void> _handleLogin() async {
    io.printSection('User Authentication');
    final username = io.readRequiredString('Username');
    final password = io.readPassword('Password');

    final user = await context.authService.login(
      username: username,
      password: password,
    );
    io.printSuccess(
      'Welcome, ${user.displayName}! Role: ${user.role.displayName}.',
    );

    final MenuScreen dashboard = _resolveDashboard(user.role);
    await dashboard.show();
  }

  /// Polymorphically resolves the appropriate role-based [MenuScreen].
  MenuScreen _resolveDashboard(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return AdminMenuScreen(context);
      case UserRole.teacher:
        return TeacherMenuScreen(context);
      case UserRole.student:
        return StudentMenuScreen(context);
    }
  }

  Future<void> _checkHealth() async {
    final result = await context.apiClient.getObject('/health');
    io.printSuccess(
      'Connected to ${result['service'] ?? 'API'} '
      '(status: ${result['status'] ?? 'ok'}).',
    );
  }

  void _printDemoCredentials() {
    io.printKeyValueBox('Default Demo Accounts (Seeded Server)', {
      'Admin': 'admin / admin123',
      'Teacher 1 (Prof. Marcus Chen)': 'teacher1 / teacher123',
      'Teacher 2 (Dr. Sofia Patel)': 'teacher2 / teacher123',
      'Student 1 (Alice Johnson)': 'student1 / student123',
      'Student 2 (Bob Williams)': 'student2 / student123',
    });
  }
}
