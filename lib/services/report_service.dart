import '../models/models.dart';
import 'academic_result_service.dart';
import 'attendance_service.dart';
import 'course_service.dart';
import 'enrollment_service.dart';
import 'student_service.dart';
import 'teacher_service.dart';

/// Business logic for institutional Reports and aggregated student profiles:
/// 1. Total number of students
/// 2. Total number of courses
/// 3. Student enrollment reports
/// 4. Attendance reports
/// 5. Student grade reports
class ReportService {
  final StudentService _studentService;
  final TeacherService _teacherService;
  final CourseService _courseService;
  final EnrollmentService _enrollmentService;
  final AttendanceService _attendanceService;
  final AcademicResultService _resultService;

  ReportService({
    required StudentService studentService,
    required TeacherService teacherService,
    required CourseService courseService,
    required EnrollmentService enrollmentService,
    required AttendanceService attendanceService,
    required AcademicResultService resultService,
  })  : _studentService = studentService,
        _teacherService = teacherService,
        _courseService = courseService,
        _enrollmentService = enrollmentService,
        _attendanceService = attendanceService,
        _resultService = resultService;

  Future<int> getTotalStudentsCount() async {
    final students = await _studentService.getAllStudents();
    return students.length;
  }

  Future<int> getTotalCoursesCount() async {
    final courses = await _courseService.getAllCourses();
    return courses.length;
  }

  /// Builds a rich individual student profile combining personal info,
  /// enrolled courses, overall attendance percentage, and academic report.
  Future<StudentProfile> getStudentProfile(String studentId) async {
    final student = await _studentService.getStudentById(studentId);
    final courses =
        await _enrollmentService.getCoursesEnrolledByStudent(student.id);
    final attendance = await _attendanceService
        .calculateStudentAttendancePercentage(studentId: student.id);
    final academicReport =
        await _resultService.getStudentAcademicReport(student.id);

    return StudentProfile(
      student: student,
      enrolledCourses: courses,
      overallAttendance: attendance,
      academicReport: academicReport,
    );
  }

  /// Builds enrollment reports for every course with assigned teacher and students.
  Future<List<CourseEnrollmentSummary>> getEnrollmentReports() async {
    final courses = await _courseService.getAllCourses();
    final teachers = await _teacherService.getAllTeachers();
    final students = await _studentService.getAllStudents();
    final enrollments = await _enrollmentService.getAllEnrollments();

    final teacherMap = {for (final t in teachers) t.id: t};
    final studentMap = {for (final s in students) s.id: s};

    final summaries = <CourseEnrollmentSummary>[];
    for (final course in courses) {
      final enrolledStudents = <Student>[];
      for (final enr in enrollments) {
        if (enr.courseId == course.id && enr.status != 'dropped') {
          final student = studentMap[enr.studentId];
          if (student != null) {
            enrolledStudents.add(student);
          }
        }
      }
      summaries.add(
        CourseEnrollmentSummary(
          course: course,
          teacher: course.teacherId != null ? teacherMap[course.teacherId] : null,
          students: enrolledStudents,
        ),
      );
    }
    return summaries;
  }

  /// Builds attendance statistics across students (optionally filtered by course).
  Future<List<AttendanceStats>> getAttendanceReports({String? courseId}) async {
    final students = await _studentService.getAllStudents();
    final courses = await _courseService.getAllCourses();
    final enrollments = await _enrollmentService.getAllEnrollments(
      courseId: courseId,
    );
    final allAttendance = await _attendanceService.getAllAttendance(
      courseId: courseId,
    );

    final studentMap = {for (final s in students) s.id: s};
    final courseMap = {for (final c in courses) c.id: c};

    final statsList = <AttendanceStats>[];

    if (courseId != null && courseId.trim().isNotEmpty) {
      final course = courseMap[courseId.trim()];
      if (course == null) return [];

      final enrolledIds = enrollments
          .where((e) => e.status != 'dropped')
          .map((e) => e.studentId)
          .toSet();
      for (final studentId in enrolledIds) {
        final student = studentMap[studentId];
        if (student == null) continue;
        final recs = allAttendance
            .where((a) => a.studentId == studentId && a.courseId == course.id)
            .toList();
        statsList.add(
          AttendanceService.computeStatsFromRecords(
            student: student,
            records: recs,
            course: course,
          ),
        );
      }
    } else {
      for (final student in students) {
        final recs =
            allAttendance.where((a) => a.studentId == student.id).toList();
        statsList.add(
          AttendanceService.computeStatsFromRecords(
            student: student,
            records: recs,
          ),
        );
      }
    }

    return statsList;
  }

  /// Builds a comprehensive student grade report with A-F distribution and average.
  Future<GradeReport> getGradeReport({String? courseId}) async {
    final students = await _studentService.getAllStudents();
    final courses = await _courseService.getAllCourses();
    final results = await _resultService.getAllResults(courseId: courseId);

    final studentMap = {for (final s in students) s.id: s};
    final courseMap = {for (final c in courses) c.id: c};

    final distribution = <String, int>{
      'A': 0,
      'B': 0,
      'C': 0,
      'D': 0,
      'F': 0,
    };

    final rows = <StudentGradeReportRow>[];
    var scoreSum = 0.0;

    for (final result in results) {
      final student = studentMap[result.studentId];
      final course = courseMap[result.courseId];
      if (student == null || course == null) continue;
      rows.add(
        StudentGradeReportRow(
          student: student,
          course: course,
          result: result,
        ),
      );
      distribution[result.grade] = (distribution[result.grade] ?? 0) + 1;
      scoreSum += result.totalScore;
    }

    rows.sort((a, b) => b.result.totalScore.compareTo(a.result.totalScore));

    final average = rows.isEmpty
        ? 0.0
        : double.parse((scoreSum / rows.length).toStringAsFixed(2));

    return GradeReport(
      rows: rows,
      gradeDistribution: distribution,
      overallAverage: average,
    );
  }
}
