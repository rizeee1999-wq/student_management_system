import '../api/api_client.dart';
import '../models/models.dart';
import '../services/services.dart';
import '../utils/utils.dart';

/// Dependency container holding shared UI I/O and business service instances.
class AppContext {
  final ConsoleIO io;
  final ApiClient apiClient;
  final AuthService authService;
  final StudentService studentService;
  final TeacherService teacherService;
  final CourseService courseService;
  final EnrollmentService enrollmentService;
  final AttendanceService attendanceService;
  final AcademicResultService resultService;
  final ReportService reportService;

  AppContext({
    required this.io,
    required this.apiClient,
    required this.authService,
    required this.studentService,
    required this.teacherService,
    required this.courseService,
    required this.enrollmentService,
    required this.attendanceService,
    required this.resultService,
    required this.reportService,
  });

  factory AppContext.create({
    required ConsoleIO io,
    required ApiClient apiClient,
  }) {
    final authService = AuthService(apiClient);
    final studentService = StudentService(apiClient);
    final teacherService = TeacherService(apiClient);
    final courseService = CourseService(apiClient);
    final enrollmentService = EnrollmentService(
      apiClient,
      studentService: studentService,
      courseService: courseService,
    );
    final attendanceService = AttendanceService(
      apiClient,
      studentService: studentService,
      courseService: courseService,
    );
    final resultService = AcademicResultService(
      apiClient,
      studentService: studentService,
      courseService: courseService,
      enrollmentService: enrollmentService,
    );
    final reportService = ReportService(
      studentService: studentService,
      teacherService: teacherService,
      courseService: courseService,
      enrollmentService: enrollmentService,
      attendanceService: attendanceService,
      resultService: resultService,
    );

    return AppContext(
      io: io,
      apiClient: apiClient,
      authService: authService,
      studentService: studentService,
      teacherService: teacherService,
      courseService: courseService,
      enrollmentService: enrollmentService,
      attendanceService: attendanceService,
      resultService: resultService,
      reportService: reportService,
    );
  }
}

/// Abstract base class for all console menu screens.
///
/// Demonstrates polymorphism via [show] and centralizes crash-proof error
/// handling in [runGuarded] plus reusable table/report renderers.
abstract class MenuScreen {
  final AppContext context;

  MenuScreen(this.context);

  ConsoleIO get io => context.io;

  String get screenTitle;

  Future<void> show();

  /// Executes [action] safely so validation, auth, network, JSON, and API
  /// errors are reported clearly without ever crashing the application.
  Future<void> runGuarded(Future<void> Function() action) async {
    try {
      await action();
    } on AuthenticationException catch (e) {
      io.printError('Authentication / Access Error: ${e.message}');
    } on DuplicateRecordException catch (e) {
      io.printError('Duplicate Record: ${e.message}');
    } on NotFoundException catch (e) {
      io.printError('Not Found: ${e.message}');
    } on ValidationException catch (e) {
      io.printError('Validation Error: ${e.message}');
    } on NetworkException catch (e) {
      io.printError('Network Error: ${e.message}');
    } on JsonParsingException catch (e) {
      io.printError('Data Parsing Error: ${e.message}');
    } on ApiException catch (e) {
      io.printError('API Error (HTTP ${e.statusCode}): ${e.message}');
    } on AppException catch (e) {
      io.printError(e.message);
    } catch (e) {
      io.printError('Unexpected error occurred: $e');
    }
  }

  /// Displays a polymorphic profile card for any [Person] subclass.
  void renderPersonProfile(Person person) {
    io.printKeyValueBox(
      '${person.role} Profile — ${person.name}',
      person.getDisplayProfile(),
    );
  }

  void renderStudentTable(List<Student> students) {
    io.printTable(
      ['ID', 'Code', 'Name', 'Major', 'Year', 'Email', 'Phone'],
      students
          .map(
            (s) => [
              s.id,
              s.studentCode,
              s.name,
              s.major,
              'Year ${s.yearLevel}',
              s.email,
              s.phone,
            ],
          )
          .toList(),
      emptyMessage: 'No students found.',
    );
  }

  void renderTeacherTable(List<Teacher> teachers) {
    io.printTable(
      ['ID', 'Code', 'Name', 'Department', 'Specialization', 'Email'],
      teachers
          .map(
            (t) => [
              t.id,
              t.employeeCode,
              t.name,
              t.department,
              t.specialization,
              t.email,
            ],
          )
          .toList(),
      emptyMessage: 'No teachers found.',
    );
  }

  void renderCourseTable(List<Course> courses, {Map<String, Teacher>? teachers}) {
    io.printTable(
      ['ID', 'Code', 'Title', 'Credits', 'Assigned Teacher'],
      courses.map((c) {
        String teacherLabel;
        if (c.teacherId == null) {
          teacherLabel = 'Unassigned';
        } else {
          final teacher = teachers?[c.teacherId];
          teacherLabel = teacher != null
              ? '${teacher.name} (${teacher.id})'
              : c.teacherId!;
        }
        return [
          c.id,
          c.code,
          c.title,
          c.credits.toString(),
          teacherLabel,
        ];
      }).toList(),
      emptyMessage: 'No courses found.',
    );
  }

  void renderAcademicReport(StudentAcademicReport report) {
    io.printSection(
      'Academic Report — ${report.student.name} (${report.student.studentCode})',
    );
    io.writeln(
      'Formula: Total = Assignment (20%) + Midterm (30%) + Final (50%) | '
      'Scale: A>=90, B>=80, C>=70, D>=60, F<60',
    );
    io.printTable(
      [
        'Course',
        'Title',
        'Cr',
        'Assign',
        'Midterm',
        'Final',
        'Total',
        'Grade',
      ],
      report.entries.map((entry) {
        final r = entry.result;
        return [
          entry.course.code,
          entry.course.title,
          entry.course.credits.toString(),
          r?.assignmentScore?.toStringAsFixed(1) ?? '-',
          r?.midtermScore?.toStringAsFixed(1) ?? '-',
          r?.finalScore?.toStringAsFixed(1) ?? '-',
          r != null ? r.totalScore.toStringAsFixed(2) : '-',
          r?.grade ?? 'N/A',
        ];
      }).toList(),
      emptyMessage: 'No courses or academic results found for this student.',
    );

    if (report.recordedResults.isNotEmpty) {
      io.printInfo(
        'Courses Graded: ${report.recordedResults.length} | '
        'Average Score: ${report.averageScore.toStringAsFixed(2)} | '
        'Weighted GPA: ${report.gpa.toStringAsFixed(2)} / 4.00',
      );
    }
  }

  void renderAttendanceStatsTable(List<AttendanceStats> statsList) {
    io.printTable(
      [
        'Student ID',
        'Student Name',
        'Scope',
        'Sessions',
        'Present',
        'Late',
        'Absent',
        'Excused',
        'Attendance %',
      ],
      statsList
          .map(
            (s) => [
              s.studentId,
              s.studentName,
              s.courseLabel ?? 'All Courses',
              s.totalSessions.toString(),
              s.presentCount.toString(),
              s.lateCount.toString(),
              s.absentCount.toString(),
              s.excusedCount.toString(),
              '${s.attendancePercentage.toStringAsFixed(1)}%',
            ],
          )
          .toList(),
      emptyMessage: 'No attendance records found.',
    );
  }
}
