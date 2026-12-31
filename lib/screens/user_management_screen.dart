import '../models/models.dart';
import '../utils/validators.dart';
import 'menu_screen.dart';

/// Admin-only screen for managing system user accounts and roles.
class UserManagementScreen extends MenuScreen {
  UserManagementScreen(super.context);

  @override
  String get screenTitle => 'User & Role Management (Admin)';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Display All User Accounts & Roles',
        'Create New User Account',
        'Update User Role / Details',
        'Delete User Account',
      ]);

      final choice = io.readMenuChoice(0, 4);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(_displayUsers);
        case 2:
          await runGuarded(_createUser);
        case 3:
          await runGuarded(_updateUser);
        case 4:
          await runGuarded(_deleteUser);
      }
      io.pause();
    }
  }

  Future<void> _displayUsers() async {
    io.printSection('Registered User Accounts');
    final users = await context.authService.getAllUsers();
    io.printTable(
      ['User ID', 'Username', 'Display Name', 'Role', 'Email', 'Linked Person'],
      users
          .map(
            (u) => [
              u.id,
              u.username,
              u.displayName,
              u.role.displayName,
              u.email,
              u.linkedPersonId ?? '-',
            ],
          )
          .toList(),
      emptyMessage: 'No user accounts found.',
    );
  }

  Future<void> _createUser() async {
    io.printSection('Create New User Account');
    final username = io.readRequiredString(
      'Username',
      validator: Validators.validateUsername,
    );
    final password = io.readPassword('Password (min 4 characters)');
    final displayName = io.readRequiredString('Display Name');
    final email = io.readRequiredString(
      'Email',
      validator: Validators.validateEmail,
    );
    final role = _selectRole();

    String? linkedPersonId;
    if (role == UserRole.student) {
      final students = await context.studentService.getAllStudents();
      renderStudentTable(students);
      final chosen = io.readOptionalString(
        'Link to Student ID (e.g. STU-3, optional)',
      );
      linkedPersonId = chosen.isEmpty ? null : chosen;
    } else if (role == UserRole.teacher) {
      final teachers = await context.teacherService.getAllTeachers();
      renderTeacherTable(teachers);
      final chosen = io.readOptionalString(
        'Link to Teacher ID (e.g. TCH-3, optional)',
      );
      linkedPersonId = chosen.isEmpty ? null : chosen;
    }

    final created = await context.authService.createUser(
      username: username,
      password: password,
      role: role,
      displayName: displayName,
      email: email,
      linkedPersonId: linkedPersonId,
    );
    io.printSuccess('User account created: ${created.getSummary()} (${created.id})');
  }

  Future<void> _updateUser() async {
    io.printSection('Update User Role / Account Details');
    await _displayUsers();

    final id = io.readRequiredString('Enter User ID to update (e.g. USR-2)');
    final users = await context.authService.getAllUsers();
    final match = users.where((u) => u.id == id).toList();
    if (match.isEmpty) {
      io.printError('User "$id" not found.');
      return;
    }
    final existing = match.first;

    io.printInfo('Press Enter to keep current values.');
    final displayName = io.readOptionalString(
      'Display Name',
      currentValue: existing.displayName,
    );
    final email = io.readOptionalString(
      'Email',
      currentValue: existing.email,
      validator: Validators.validateEmail,
    );

    UserRole role = existing.role;
    if (io.confirm('Change user role (current: ${existing.role.displayName})?')) {
      role = _selectRole();
    }

    String? linkedId = existing.linkedPersonId;
    var updateLinked = false;
    if (role != UserRole.admin &&
        io.confirm('Update linked Student/Teacher ID?')) {
      updateLinked = true;
      final input = io.readOptionalString(
        'Linked Person ID (leave blank to unlink)',
        currentValue: existing.linkedPersonId ?? '',
      );
      linkedId = input.isEmpty ? null : input;
    }

    String? newPassword;
    if (io.confirm('Reset password for this user?')) {
      newPassword = io.readPassword('New Password (min 4 characters)');
    }

    final updated = await context.authService.updateUser(
      id: existing.id,
      displayName: displayName,
      email: email,
      role: role,
      linkedPersonId: linkedId,
      updateLinkedPerson: updateLinked,
      password: newPassword,
    );
    io.printSuccess('User account updated: ${updated.getSummary()}');
  }

  Future<void> _deleteUser() async {
    io.printSection('Delete User Account');
    await _displayUsers();

    final id = io.readRequiredString('Enter User ID to delete');
    if (!io.confirm('Are you sure you want to delete user "$id"?')) {
      io.printInfo('Delete cancelled.');
      return;
    }

    await context.authService.deleteUser(id);
    io.printSuccess('User account "$id" deleted.');
  }

  UserRole _selectRole() {
    io.writeln('Select User Role:');
    io.writeln('  1. Admin');
    io.writeln('  2. Teacher');
    io.writeln('  3. Student');
    final choice = io.readMenuChoice(1, 3, prompt: 'Role');
    switch (choice) {
      case 1:
        return UserRole.admin;
      case 2:
        return UserRole.teacher;
      default:
        return UserRole.student;
    }
  }
}
