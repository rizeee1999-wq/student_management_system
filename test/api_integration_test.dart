import 'package:student_management_system/api/api.dart';
import 'package:student_management_system/models/models.dart';
import 'package:student_management_system/server/data_store.dart';
import 'package:student_management_system/server/rest_api_server.dart';
import 'package:student_management_system/services/services.dart';
import 'package:student_management_system/utils/exceptions.dart';
import 'package:test/test.dart';

void main() {
  late RestApiServer server;
  late AuthSession session;
  late ApiClient api;
  late AuthService authService;
  late StudentService studentService;
  late TeacherService teacherService;
  late CourseService courseService;
  late EnrollmentService enrollmentService;
  late AttendanceService attendanceService;
  late AcademicResultService resultService;
  late ReportService reportService;

  setUp(() async {
    server = RestApiServer(store: DataStore(), port: 0);
    await server.start();

    session = AuthSession();
    api = ApiClient(config: ApiConfig(baseUrl: server.baseUrl), session: session);
    authService = AuthService(api);
    studentService = StudentService(api);
    teacherService = TeacherService(api);
    courseService = CourseService(api);
    enrollmentService = EnrollmentService(
      api,
      studentService: studentService,
      courseService: courseService,
    );
    attendanceService = AttendanceService(
      api,
      studentService: studentService,
      courseService: courseService,
    );
    resultService = AcademicResultService(
      api,
      studentService: studentService,
      courseService: courseService,
      enrollmentService: enrollmentService,
    );
    reportService = ReportService(
      studentService: studentService,
      teacherService: teacherService,
      courseService: courseService,
      enrollmentService: enrollmentService,
      attendanceService: attendanceService,
      resultService: resultService,
    );
  });

  tearDown(() async {
    api.close();
    await server.stop();
  });

  group('Authentication & Role-Based Access Control', () {
    test('Rejects unauthenticated requests and invalid credentials', () async {
      await expectLater(
        studentService.getAllStudents(),
        throwsA(isA<AuthenticationException>()),
      );

      await expectLater(
        authService.login(username: 'admin', password: 'wrong'),
        throwsA(isA<AuthenticationException>()),
      );
    });

    test('Login stores token and logout revokes token', () async {
      final user = await authService.login(username: 'admin', password: 'admin123');
      expect(user.role, UserRole.admin);
      expect(session.isAuthenticated, isTrue);
      final tokenBeforeLogout = session.token!;

      final me = await authService.fetchCurrentUser();
      expect(me.username, 'admin');

      await authService.logout();
      expect(session.isAuthenticated, isFalse);

      // Even if a stale token is re-injected, server has revoked it
      session.start(token: tokenBeforeLogout, user: user);
      await expectLater(
        authService.fetchCurrentUser(),
        throwsA(isA<AuthenticationException>()),
      );
    });

    test('Admin can manage user accounts and roles', () async {
      await authService.login(username: 'admin', password: 'admin123');
      final created = await authService.createUser(
        username: 'student3',
        password: 'pass1234',
        role: UserRole.student,
        displayName: 'Clara Nguyen',
        email: 'clara@academy.edu',
        linkedPersonId: 'STU-3',
      );
      expect(created.role, UserRole.student);

      final updated = await authService.updateUser(
        id: created.id,
        role: UserRole.teacher,
        linkedPersonId: 'TCH-3',
        updateLinkedPerson: true,
      );
      expect(updated.role, UserRole.teacher);

      await authService.deleteUser(created.id);
      final users = await authService.getAllUsers();
      expect(users.any((u) => u.id == created.id), isFalse);
    });

    test('RBAC restricts Student and Teacher write operations', () async {
      // Student role cannot create/delete students or access other students
      await authService.login(username: 'student1', password: 'student123');
      final visibleStudents = await studentService.getAllStudents();
      expect(visibleStudents.length, 1);
      expect(visibleStudents.first.id, 'STU-1');

      await expectLater(
        studentService.getStudentById('STU-2'),
        throwsA(isA<AuthenticationException>()),
      );
      await expectLater(
        studentService.createStudent(
          studentCode: 'STU999',
          name: 'Blocked',
          email: 'blocked@academy.edu',
          phone: '555-9999',
          major: 'CS',
          yearLevel: 1,
        ),
        throwsA(isA<AuthenticationException>()),
      );

      await authService.logout();

      // Teacher role can record attendance/results, but cannot delete courses
      await authService.login(username: 'teacher1', password: 'teacher123');
      final att = await attendanceService.recordAttendance(
        studentId: 'STU-1',
        courseId: 'CRS-1',
        date: '2026-10-15',
        status: AttendanceStatus.present,
      );
      expect(att.status, AttendanceStatus.present);

      await expectLater(
        courseService.deleteCourse('CRS-1'),
        throwsA(isA<AuthenticationException>()),
      );
    });
  });

  group('Functional Requirements End-to-End', () {
    setUp(() async {
      await authService.login(username: 'admin', password: 'admin123');
    });

    test('1. Student Management CRUD, search, duplicate guard & profile', () async {
      final created = await studentService.createStudent(
        studentCode: 'STU099',
        name: 'Grace Hopper',
        email: 'grace.hopper@academy.edu',
        phone: '+1-555-9900',
        major: 'Computer Science',
        yearLevel: 4,
      );
      expect(created.id, startsWith('STU-'));

      // Duplicate code prevented
      await expectLater(
        studentService.createStudent(
          studentCode: 'STU099',
          name: 'Other',
          email: 'other@academy.edu',
          phone: '+1-555-9901',
          major: 'Math',
          yearLevel: 1,
        ),
        throwsA(isA<DuplicateRecordException>()),
      );

      // Search by name and by ID
      final byName = await studentService.searchStudents('Hopper');
      expect(byName.map((s) => s.id), contains(created.id));

      final byId = await studentService.searchStudents(created.id);
      expect(byId.length, 1);

      // Update
      final updated = await studentService.updateStudent(
        id: created.id,
        studentCode: created.studentCode,
        name: 'Rear Admiral Grace Hopper',
        email: created.email,
        phone: created.phone,
        major: 'Systems Engineering',
        yearLevel: 4,
        enrollmentDate: created.enrollmentDate,
      );
      expect(updated.major, 'Systems Engineering');

      // Profile
      final profile = await reportService.getStudentProfile('STU-1');
      expect(profile.student.name, 'Alice Johnson');
      expect(profile.enrolledCourses.length, greaterThanOrEqualTo(3));
      expect(profile.academicReport.gpa, greaterThan(3.0));

      // Delete
      await studentService.deleteStudent(created.id);
      await expectLater(
        studentService.getStudentById(created.id),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('2. Course Management CRUD & Teacher Assignment', () async {
      final teacher = await teacherService.createTeacher(
        employeeCode: 'TCH099',
        name: 'Dr. Alan Turing',
        email: 'a.turing@academy.edu',
        phone: '+1-555-8800',
        department: 'Computer Science',
        specialization: 'Theory of Computation',
      );

      final course = await courseService.createCourse(
        code: 'CS499',
        title: 'Computability Theory',
        description: 'Turing machines and decidability.',
        credits: 4,
      );
      expect(course.teacherId, isNull);

      final assigned = await courseService.assignTeacher(
        courseId: course.id,
        teacherId: teacher.id,
      );
      expect(assigned.teacherId, teacher.id);

      final updated = await courseService.updateCourse(
        id: course.id,
        code: 'CS499',
        title: 'Advanced Computability',
        description: course.description,
        credits: 3,
        teacherId: teacher.id,
      );
      expect(updated.title, 'Advanced Computability');
      expect(updated.credits, 3);

      await courseService.deleteCourse(course.id);
      await expectLater(
        courseService.getCourseById(course.id),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('3. Enrollment Management & Duplicate Prevention', () async {
      // STU-2 is not yet enrolled in CRS-2
      final enr = await enrollmentService.enrollStudent(
        studentId: 'STU-2',
        courseId: 'CRS-2',
      );
      expect(enr.studentId, 'STU-2');

      // Duplicate enrollment must be prevented
      await expectLater(
        enrollmentService.enrollStudent(studentId: 'STU-2', courseId: 'CRS-2'),
        throwsA(isA<DuplicateRecordException>()),
      );

      final studentsInCrs2 =
          await enrollmentService.getStudentsEnrolledInCourse('CRS-2');
      expect(studentsInCrs2.map((s) => s.id), contains('STU-2'));

      final coursesForStu2 =
          await enrollmentService.getCoursesEnrolledByStudent('STU-2');
      expect(coursesForStu2.map((c) => c.id), contains('CRS-2'));

      // Remove enrollment
      await enrollmentService.removeEnrollment(enr.id);
      final afterRemoval =
          await enrollmentService.getCoursesEnrolledByStudent('STU-2');
      expect(afterRemoval.map((c) => c.id), isNot(contains('CRS-2')));
    });

    test('4. Attendance Management & Percentage Calculation', () async {
      final recorded = await attendanceService.recordAttendance(
        studentId: 'STU-2',
        courseId: 'CRS-4',
        date: '2026-10-01',
        status: AttendanceStatus.absent,
        remarks: 'Missed class',
      );

      // Duplicate attendance on same day rejected
      await expectLater(
        attendanceService.recordAttendance(
          studentId: 'STU-2',
          courseId: 'CRS-4',
          date: '2026-10-01',
          status: AttendanceStatus.present,
        ),
        throwsA(isA<DuplicateRecordException>()),
      );

      // Non-enrolled student rejected
      await expectLater(
        attendanceService.recordAttendance(
          studentId: 'STU-2',
          courseId: 'CRS-3',
          date: '2026-10-01',
          status: AttendanceStatus.present,
        ),
        throwsA(isA<ValidationException>()),
      );

      // Update attendance
      final updated = await attendanceService.updateAttendance(
        id: recorded.id,
        status: AttendanceStatus.present,
        remarks: 'Corrected',
      );
      expect(updated.status, AttendanceStatus.present);

      final byCourse = await attendanceService.getAttendanceByCourse('CRS-4');
      expect(byCourse.any((a) => a.id == recorded.id), isTrue);

      final stats = await attendanceService.calculateStudentAttendancePercentage(
        studentId: 'STU-2',
        courseId: 'CRS-4',
      );
      expect(stats.totalSessions, 1);
      expect(stats.attendancePercentage, 100.0);
    });

    test('5. Academic Results: component entry, total, grade & report', () async {
      // STU-4 is enrolled in CRS-4 and has no result yet
      final r1 = await resultService.recordAssignmentScore(
        studentId: 'STU-4',
        courseId: 'CRS-4',
        score: 90,
      );
      expect(r1.assignmentScore, 90);
      expect(r1.midtermScore, isNull);

      final r2 = await resultService.recordMidtermScore(
        studentId: 'STU-4',
        courseId: 'CRS-4',
        score: 80,
      );
      expect(r2.id, r1.id);
      expect(r2.assignmentScore, 90);
      expect(r2.midtermScore, 80);

      final r3 = await resultService.recordFinalScore(
        studentId: 'STU-4',
        courseId: 'CRS-4',
        score: 84,
      );
      // 90*0.20 + 80*0.30 + 84*0.50 = 18 + 24 + 42 = 84.0 -> B
      expect(r3.totalScore, 84.0);
      expect(r3.grade, 'B');

      final report = await resultService.getStudentAcademicReport('STU-4');
      expect(report.entries.length, 2);
      expect(report.recordedResults.length, 2);
    });

    test('6. Institutional Reports', () async {
      expect(await reportService.getTotalStudentsCount(), 4);
      expect(await reportService.getTotalCoursesCount(), 4);

      final enrollments = await reportService.getEnrollmentReports();
      expect(enrollments.length, 4);

      final attendance = await reportService.getAttendanceReports();
      expect(attendance.length, 4);

      final grades = await reportService.getGradeReport();
      expect(grades.rows.length, 8);
      expect(grades.gradeDistribution['A'], greaterThan(0));
      expect(grades.overallAverage, greaterThan(0));
    });
  });

  group('Network Error Handling', () {
    test('Unreachable server throws NetworkException cleanly', () async {
      final deadClient = ApiClient(
        config: ApiConfig(
          baseUrl: 'http://127.0.0.1:1',
          timeout: const Duration(seconds: 2),
        ),
        session: AuthSession(),
      );
      addTearDown(deadClient.close);

      await expectLater(
        deadClient.getObject('/health'),
        throwsA(isA<NetworkException>()),
      );
    });
  });
}
