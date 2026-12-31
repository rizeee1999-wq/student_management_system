import '../utils/validators.dart';
import 'menu_screen.dart';

/// Console screen for Functional Requirement 1: Student Management.
class StudentManagementScreen extends MenuScreen {
  final bool readOnly;

  StudentManagementScreen(super.context, {this.readOnly = false});

  @override
  String get screenTitle =>
      readOnly ? 'Student Directory (View Only)' : 'Student Management';

  @override
  Future<void> show() async {
    while (true) {
      final options = readOnly
          ? [
              'Display All Students',
              'Search Students by ID or Name',
              'View Individual Student Profile',
            ]
          : [
              'Add New Student',
              'Display All Students',
              'Search Students by ID or Name',
              'Update Student Information',
              'Delete Student Record',
              'View Individual Student Profile',
            ];

      io.printMenu(screenTitle, options);
      final choice = io.readMenuChoice(0, options.length);
      if (choice == 0) return;

      if (readOnly) {
        switch (choice) {
          case 1:
            await runGuarded(_displayAllStudents);
          case 2:
            await runGuarded(_searchStudents);
          case 3:
            await runGuarded(_viewStudentProfile);
        }
      } else {
        switch (choice) {
          case 1:
            await runGuarded(_addStudent);
          case 2:
            await runGuarded(_displayAllStudents);
          case 3:
            await runGuarded(_searchStudents);
          case 4:
            await runGuarded(_updateStudent);
          case 5:
            await runGuarded(_deleteStudent);
          case 6:
            await runGuarded(_viewStudentProfile);
        }
      }
      io.pause();
    }
  }

  Future<void> _addStudent() async {
    io.printSection('Add New Student');
    final code = io.readRequiredString(
      'Student Code (e.g. STU005)',
      validator: (v) => Validators.validateCode(v, 'Student code'),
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
    final major = io.readRequiredString('Major / Program');
    final yearLevel = io.readInt('Year Level (1-6)', min: 1, max: 6);
    final enrollmentDate = io.readDate('Enrollment Date');

    final created = await context.studentService.createStudent(
      studentCode: code,
      name: name,
      email: email,
      phone: phone,
      major: major,
      yearLevel: yearLevel,
      enrollmentDate: enrollmentDate,
    );
    io.printSuccess('Student created: ${created.getSummary()} (ID: ${created.id})');
  }

  Future<void> _displayAllStudents() async {
    io.printSection('All Students');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    io.printInfo('Total students: ${students.length}');
  }

  Future<void> _searchStudents() async {
    io.printSection('Search Students');
    final query = io.readRequiredString('Enter Student ID, Code, Name, or Major');
    final matches = await context.studentService.searchStudents(query);
    renderStudentTable(matches);
    io.printInfo('Matches found: ${matches.length}');
  }

  Future<void> _updateStudent() async {
    io.printSection('Update Student Information');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final id = io.readRequiredString('Enter Student ID to update (e.g. STU-1)');
    final existing = await context.studentService.getStudentById(id);

    io.printInfo('Press Enter to keep the current value.');
    final code = io.readOptionalString(
      'Student Code',
      currentValue: existing.studentCode,
      validator: (v) => Validators.validateCode(v, 'Student code'),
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
    final major = io.readOptionalString('Major', currentValue: existing.major);
    final yearLevel = io.readInt(
      'Year Level (1-6)',
      min: 1,
      max: 6,
      defaultValue: existing.yearLevel,
    );
    final enrollmentDate = io.readDate(
      'Enrollment Date',
      defaultValue: existing.enrollmentDate,
    );

    final updated = await context.studentService.updateStudent(
      id: existing.id,
      studentCode: code,
      name: name,
      email: email,
      phone: phone,
      major: major,
      yearLevel: yearLevel,
      enrollmentDate: enrollmentDate,
    );
    io.printSuccess('Student updated: ${updated.getSummary()}');
  }

  Future<void> _deleteStudent() async {
    io.printSection('Delete Student Record');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final id = io.readRequiredString('Enter Student ID to delete');
    final target = await context.studentService.getStudentById(id);

    io.printWarning(
      'Deleting "${target.name}" (${target.id}) will also remove their '
      'enrollments, attendance records, and academic results.',
    );
    if (!io.confirm('Are you sure you want to permanently delete this student?')) {
      io.printInfo('Delete cancelled.');
      return;
    }

    await context.studentService.deleteStudent(target.id);
    io.printSuccess('Student "${target.name}" (${target.id}) deleted.');
  }

  Future<void> _viewStudentProfile() async {
    io.printSection('Individual Student Profile');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final id = io.readRequiredString('Enter Student ID to inspect');
    final profile = await context.reportService.getStudentProfile(id);

    renderPersonProfile(profile.student);

    io.printSection('Enrolled Courses (${profile.enrolledCourses.length})');
    renderCourseTable(profile.enrolledCourses);

    io.printSection('Overall Attendance Summary');
    renderAttendanceStatsTable([profile.overallAttendance]);

    renderAcademicReport(profile.academicReport);
  }
}
