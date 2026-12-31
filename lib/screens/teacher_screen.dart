import '../utils/validators.dart';
import 'menu_screen.dart';

/// Console screen for managing Teachers (faculty records and assigned courses).
class TeacherManagementScreen extends MenuScreen {
  TeacherManagementScreen(super.context);

  @override
  String get screenTitle => 'Teacher Management';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Add New Teacher',
        'Display All Teachers',
        'Update Teacher Information',
        'Delete Teacher Record',
        'View Teacher Profile & Assigned Courses',
      ]);

      final choice = io.readMenuChoice(0, 5);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(_addTeacher);
        case 2:
          await runGuarded(_displayAllTeachers);
        case 3:
          await runGuarded(_updateTeacher);
        case 4:
          await runGuarded(_deleteTeacher);
        case 5:
          await runGuarded(_viewTeacherProfile);
      }
      io.pause();
    }
  }

  Future<void> _addTeacher() async {
    io.printSection('Add New Teacher');
    final code = io.readRequiredString(
      'Employee Code (e.g. TCH004)',
      validator: (v) => Validators.validateCode(v, 'Employee code'),
    );
    final name = io.readRequiredString('Full Name');
    final email = io.readRequiredString(
      'Email',
      validator: Validators.validateEmail,
    );
    final phone = io.readRequiredString(
      'Phone Number',
      validator: Validators.validatePhone,
    );
    final department = io.readRequiredString('Department');
    final specialization = io.readRequiredString('Specialization');

    final created = await context.teacherService.createTeacher(
      employeeCode: code,
      name: name,
      email: email,
      phone: phone,
      department: department,
      specialization: specialization,
    );
    io.printSuccess('Teacher created: ${created.getSummary()} (ID: ${created.id})');
  }

  Future<void> _displayAllTeachers() async {
    io.printSection('All Teachers');
    final teachers = await context.teacherService.getAllTeachers();
    renderTeacherTable(teachers);
    io.printInfo('Total teachers: ${teachers.length}');
  }

  Future<void> _updateTeacher() async {
    io.printSection('Update Teacher Information');
    final teachers = await context.teacherService.getAllTeachers();
    renderTeacherTable(teachers);
    if (teachers.isEmpty) return;

    final id = io.readRequiredString('Enter Teacher ID to update (e.g. TCH-1)');
    final existing = await context.teacherService.getTeacherById(id);

    io.printInfo('Press Enter to keep the current value.');
    final code = io.readOptionalString(
      'Employee Code',
      currentValue: existing.employeeCode,
      validator: (v) => Validators.validateCode(v, 'Employee code'),
    );
    final name = io.readOptionalString('Full Name', currentValue: existing.name);
    final email = io.readOptionalString(
      'Email',
      currentValue: existing.email,
      validator: Validators.validateEmail,
    );
    final phone = io.readOptionalString(
      'Phone',
      currentValue: existing.phone,
      validator: Validators.validatePhone,
    );
    final department = io.readOptionalString(
      'Department',
      currentValue: existing.department,
    );
    final specialization = io.readOptionalString(
      'Specialization',
      currentValue: existing.specialization,
    );

    final updated = await context.teacherService.updateTeacher(
      id: existing.id,
      employeeCode: code,
      name: name,
      email: email,
      phone: phone,
      department: department,
      specialization: specialization,
    );
    io.printSuccess('Teacher updated: ${updated.getSummary()}');
  }

  Future<void> _deleteTeacher() async {
    io.printSection('Delete Teacher Record');
    final teachers = await context.teacherService.getAllTeachers();
    renderTeacherTable(teachers);
    if (teachers.isEmpty) return;

    final id = io.readRequiredString('Enter Teacher ID to delete');
    final target = await context.teacherService.getTeacherById(id);

    io.printWarning(
      'Deleting "${target.name}" (${target.id}) will unassign them from any assigned courses.',
    );
    if (!io.confirm('Are you sure you want to delete this teacher?')) {
      io.printInfo('Delete cancelled.');
      return;
    }

    await context.teacherService.deleteTeacher(target.id);
    io.printSuccess('Teacher "${target.name}" (${target.id}) deleted.');
  }

  Future<void> _viewTeacherProfile() async {
    io.printSection('Teacher Profile & Assigned Courses');
    final teachers = await context.teacherService.getAllTeachers();
    renderTeacherTable(teachers);
    if (teachers.isEmpty) return;

    final id = io.readRequiredString('Enter Teacher ID to inspect');
    final teacher = await context.teacherService.getTeacherById(id);
    final courses = await context.courseService.getAllCourses(teacherId: teacher.id);

    renderPersonProfile(teacher);
    io.printSection('Assigned Courses (${courses.length})');
    renderCourseTable(courses, teachers: {teacher.id: teacher});
  }
}
