import '../models/models.dart';
import 'academic_result_screen.dart';
import 'attendance_screen.dart';
import 'course_screen.dart';
import 'enrollment_screen.dart';
import 'menu_screen.dart';
import 'report_screen.dart';
import 'student_screen.dart';
import 'teacher_screen.dart';
import 'user_management_screen.dart';

/// Main dashboard for users logged in with the [UserRole.admin] role.
class AdminMenuScreen extends MenuScreen {
  AdminMenuScreen(super.context);

  @override
  String get screenTitle => 'Admin Dashboard';

  @override
  Future<void> show() async {
    while (context.authService.session.isAuthenticated) {
      final user = context.authService.session.currentUser!;
      io.printMenu(
        screenTitle,
        const [
          'Student Management',
          'Teacher Management',
          'Course Management',
          'Enrollment Management',
          'Attendance Management',
          'Academic Results Management',
          'Reports & Analytics',
          'User & Role Management',
          'View My Admin Profile',
        ],
        subtitle: 'Logged in as: ${user.displayName} (@${user.username}) [Admin]',
      );

      final choice = io.readMenuChoice(0, 9, prompt: 'Select module (0 to Logout)');
      if (choice == 0) {
        await _logout();
        return;
      }

      switch (choice) {
        case 1:
          await StudentManagementScreen(context).show();
        case 2:
          await TeacherManagementScreen(context).show();
        case 3:
          await CourseManagementScreen(context).show();
        case 4:
          await EnrollmentManagementScreen(context).show();
        case 5:
          await AttendanceManagementScreen(context).show();
        case 6:
          await AcademicResultScreen(context).show();
        case 7:
          await ReportScreen(context).show();
        case 8:
          await UserManagementScreen(context).show();
        case 9:
          await runGuarded(() async {
            final adminProfile = AdminUser(
              id: user.id,
              adminCode: 'ADM-${user.id}',
              name: user.displayName,
              email: user.email,
              phone: '+1-555-0001',
              department: 'Academic Administration',
            );
            renderPersonProfile(adminProfile);
          });
          io.pause();
      }
    }
  }

  Future<void> _logout() async {
    await context.authService.logout();
    io.printSuccess('Logged out successfully.');
  }
}

/// Main dashboard for users logged in with the [UserRole.teacher] role.
class TeacherMenuScreen extends MenuScreen {
  TeacherMenuScreen(super.context);

  @override
  String get screenTitle => 'Teacher Dashboard';

  @override
  Future<void> show() async {
    while (context.authService.session.isAuthenticated) {
      final user = context.authService.session.currentUser!;
      io.printMenu(
        screenTitle,
        const [
          'View My Assigned Courses & Enrolled Students',
          'Student Directory & Profiles (View Only)',
          'Attendance Management',
          'Academic Results Management',
          'Reports & Analytics',
          'View My Teacher Profile',
        ],
        subtitle:
            'Logged in as: ${user.displayName} (@${user.username}) [Teacher]',
      );

      final choice = io.readMenuChoice(0, 6, prompt: 'Select option (0 to Logout)');
      if (choice == 0) {
        await context.authService.logout();
        io.printSuccess('Logged out successfully.');
        return;
      }

      switch (choice) {
        case 1:
          await runGuarded(_viewAssignedCourses);
          io.pause();
        case 2:
          await StudentManagementScreen(context, readOnly: true).show();
        case 3:
          await AttendanceManagementScreen(context).show();
        case 4:
          await AcademicResultScreen(context).show();
        case 5:
          await ReportScreen(context).show();
        case 6:
          await runGuarded(_viewMyProfile);
          io.pause();
      }
    }
  }

  Future<void> _viewAssignedCourses() async {
    final user = context.authService.session.currentUser!;
    final teacherId = user.linkedPersonId;
    if (teacherId == null) {
      io.printWarning('Your user account is not linked to a Teacher profile yet.');
      return;
    }

    final courses =
        await context.courseService.getAllCourses(teacherId: teacherId);
    io.printSection('My Assigned Courses (${courses.length})');
    renderCourseTable(courses);

    for (final course in courses) {
      final students =
          await context.enrollmentService.getStudentsEnrolledInCourse(course.id);
      io.printSection(
        'Enrolled Students in ${course.code} - ${course.title} (${students.length})',
      );
      renderStudentTable(students);
    }
  }

  Future<void> _viewMyProfile() async {
    final user = context.authService.session.currentUser!;
    final teacherId = user.linkedPersonId;
    if (teacherId == null) {
      io.printKeyValueBox('Teacher Account', {
        'User ID': user.id,
        'Username': user.username,
        'Name': user.displayName,
        'Email': user.email,
        'Role': user.role.displayName,
      });
      return;
    }

    final teacher = await context.teacherService.getTeacherById(teacherId);
    renderPersonProfile(teacher);
  }
}

/// Main dashboard for users logged in with the [UserRole.student] role.
class StudentMenuScreen extends MenuScreen {
  StudentMenuScreen(super.context);

  @override
  String get screenTitle => 'Student Portal';

  @override
  Future<void> show() async {
    while (context.authService.session.isAuthenticated) {
      final user = context.authService.session.currentUser!;
      io.printMenu(
        screenTitle,
        const [
          'View My Student Profile',
          'View My Enrolled Courses',
          'Browse Available Course Catalog',
          'View My Attendance & Percentage',
          'View My Academic Report & Grades',
        ],
        subtitle:
            'Logged in as: ${user.displayName} (@${user.username}) [Student]',
      );

      final choice = io.readMenuChoice(0, 5, prompt: 'Select option (0 to Logout)');
      if (choice == 0) {
        await context.authService.logout();
        io.printSuccess('Logged out successfully.');
        return;
      }

      switch (choice) {
        case 1:
          await runGuarded(_viewMyProfile);
        case 2:
          await runGuarded(_viewMyCourses);
        case 3:
          await runGuarded(_browseCatalog);
        case 4:
          await runGuarded(_viewMyAttendance);
        case 5:
          await runGuarded(_viewMyAcademicReport);
      }
      io.pause();
    }
  }

  String? _requireLinkedStudentId() {
    final id = context.authService.session.currentUser?.linkedPersonId;
    if (id == null || id.isEmpty) {
      io.printWarning(
        'Your user account is not linked to a Student record. Please contact an Admin.',
      );
      return null;
    }
    return id;
  }

  Future<void> _viewMyProfile() async {
    final studentId = _requireLinkedStudentId();
    if (studentId == null) return;
    final profile = await context.reportService.getStudentProfile(studentId);
    renderPersonProfile(profile.student);
    io.printInfo(
      'Enrolled Courses: ${profile.enrolledCourses.length} | '
      'Overall Attendance: ${profile.overallAttendance.attendancePercentage.toStringAsFixed(1)}% | '
      'GPA: ${profile.academicReport.gpa.toStringAsFixed(2)} / 4.00',
    );
  }

  Future<void> _viewMyCourses() async {
    final studentId = _requireLinkedStudentId();
    if (studentId == null) return;

    final courses =
        await context.enrollmentService.getCoursesEnrolledByStudent(studentId);
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};

    io.printSection('My Enrolled Courses (${courses.length})');
    renderCourseTable(courses, teachers: teacherMap);
  }

  Future<void> _browseCatalog() async {
    final courses = await context.courseService.getAllCourses();
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};

    io.printSection('Institution Course Catalog (${courses.length})');
    renderCourseTable(courses, teachers: teacherMap);
  }

  Future<void> _viewMyAttendance() async {
    final studentId = _requireLinkedStudentId();
    if (studentId == null) return;

    final courses =
        await context.enrollmentService.getCoursesEnrolledByStudent(studentId);
    final statsList = <AttendanceStats>[];
    for (final course in courses) {
      statsList.add(
        await context.attendanceService.calculateStudentAttendancePercentage(
          studentId: studentId,
          courseId: course.id,
        ),
      );
    }
    statsList.add(
      await context.attendanceService.calculateStudentAttendancePercentage(
        studentId: studentId,
      ),
    );

    io.printSection('My Attendance Summary');
    renderAttendanceStatsTable(statsList);

    final records =
        await context.attendanceService.getAllAttendance(studentId: studentId);
    final courseMap = {for (final c in courses) c.id: c};
    io.printSection('Detailed Attendance History');
    io.printTable(
      ['Date', 'Course', 'Status', 'Remarks'],
      records.map((r) {
        final c = courseMap[r.courseId];
        return [
          r.date,
          c != null ? '${c.code} - ${c.title}' : r.courseId,
          r.status.displayName,
          r.remarks,
        ];
      }).toList(),
      emptyMessage: 'No attendance sessions recorded yet.',
    );
  }

  Future<void> _viewMyAcademicReport() async {
    final studentId = _requireLinkedStudentId();
    if (studentId == null) return;

    final report =
        await context.resultService.getStudentAcademicReport(studentId);
    renderAcademicReport(report);
  }
}
