import 'menu_screen.dart';

/// Console screen for Functional Requirement 3: Enrollment Management.
class EnrollmentManagementScreen extends MenuScreen {
  EnrollmentManagementScreen(super.context);

  @override
  String get screenTitle => 'Enrollment Management';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Enroll Student in a Course',
        'Display Students Enrolled in a Course',
        'View Courses Enrolled by a Student',
        'Display All Enrollments',
        'Remove Student Enrollment',
      ]);

      final choice = io.readMenuChoice(0, 5);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(_enrollStudent);
        case 2:
          await runGuarded(_studentsInCourse);
        case 3:
          await runGuarded(_coursesForStudent);
        case 4:
          await runGuarded(_displayAllEnrollments);
        case 5:
          await runGuarded(_removeEnrollment);
      }
      io.pause();
    }
  }

  Future<void> _enrollStudent() async {
    io.printSection('Enroll Student in a Course');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final studentId = io.readRequiredString('Enter Student ID');

    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID');
    final enrolledDate = io.readDate('Enrollment Date');

    final created = await context.enrollmentService.enrollStudent(
      studentId: studentId,
      courseId: courseId,
      enrolledDate: enrolledDate,
    );
    io.printSuccess('Enrollment created (${created.id}): ${created.getSummary()}');
  }

  Future<void> _studentsInCourse() async {
    io.printSection('Students Enrolled in a Course');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID');
    final course = await context.courseService.getCourseById(courseId);
    final students =
        await context.enrollmentService.getStudentsEnrolledInCourse(course.id);

    io.printSection('Enrolled Students for ${course.code} - ${course.title}');
    renderStudentTable(students);
    io.printInfo('Total enrolled: ${students.length}');
  }

  Future<void> _coursesForStudent() async {
    io.printSection('Courses Enrolled by a Student');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final studentId = io.readRequiredString('Enter Student ID');
    final student = await context.studentService.getStudentById(studentId);
    final courses =
        await context.enrollmentService.getCoursesEnrolledByStudent(student.id);
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};

    io.printSection('Courses Enrolled by ${student.name} (${student.studentCode})');
    renderCourseTable(courses, teachers: teacherMap);
    io.printInfo('Total enrolled courses: ${courses.length}');
  }

  Future<void> _displayAllEnrollments() async {
    io.printSection('All Enrollments');
    final enrollments = await context.enrollmentService.getAllEnrollments();
    final students = await context.studentService.getAllStudents();
    final courses = await context.courseService.getAllCourses();

    final studentMap = {for (final s in students) s.id: s};
    final courseMap = {for (final c in courses) c.id: c};

    io.printTable(
      ['Enrollment ID', 'Student', 'Course', 'Date', 'Status'],
      enrollments.map((e) {
        final s = studentMap[e.studentId];
        final c = courseMap[e.courseId];
        return [
          e.id,
          s != null ? '${s.name} (${s.id})' : e.studentId,
          c != null ? '${c.code} - ${c.title}' : e.courseId,
          e.enrolledDate,
          e.status,
        ];
      }).toList(),
      emptyMessage: 'No enrollments found.',
    );
  }

  Future<void> _removeEnrollment() async {
    io.printSection('Remove Student Enrollment');
    await _displayAllEnrollments();

    final enrollmentId = io.readRequiredString(
      'Enter Enrollment ID to remove (e.g. ENR-1)',
    );
    if (!io.confirm(
      'Are you sure you want to remove enrollment "$enrollmentId"?',
    )) {
      io.printInfo('Removal cancelled.');
      return;
    }

    await context.enrollmentService.removeEnrollment(enrollmentId);
    io.printSuccess('Enrollment "$enrollmentId" removed.');
  }
}
