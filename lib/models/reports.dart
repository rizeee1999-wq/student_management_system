import 'academic_result.dart';
import 'course.dart';
import 'student.dart';
import 'teacher.dart';

/// Aggregated attendance statistics for a student (optionally scoped to a course).
class AttendanceStats {
  final String _studentId;
  final String _studentName;
  final String? _courseId;
  final String? _courseLabel;
  final int _totalSessions;
  final int _presentCount;
  final int _lateCount;
  final int _absentCount;
  final int _excusedCount;

  AttendanceStats({
    required String studentId,
    required String studentName,
    String? courseId,
    String? courseLabel,
    required int totalSessions,
    required int presentCount,
    required int lateCount,
    required int absentCount,
    required int excusedCount,
  })  : _studentId = studentId,
        _studentName = studentName,
        _courseId = courseId,
        _courseLabel = courseLabel,
        _totalSessions = totalSessions,
        _presentCount = presentCount,
        _lateCount = lateCount,
        _absentCount = absentCount,
        _excusedCount = excusedCount;

  String get studentId => _studentId;
  String get studentName => _studentName;
  String? get courseId => _courseId;
  String? get courseLabel => _courseLabel;
  int get totalSessions => _totalSessions;
  int get presentCount => _presentCount;
  int get lateCount => _lateCount;
  int get absentCount => _absentCount;
  int get excusedCount => _excusedCount;

  int get attendedCount => _presentCount + _lateCount;

  /// Percentage of sessions attended (Present + Late) out of total recorded sessions.
  double get attendancePercentage {
    if (_totalSessions == 0) return 0.0;
    return double.parse(
      ((attendedCount / _totalSessions) * 100.0).toStringAsFixed(2),
    );
  }
}

/// One course entry inside a student's academic report.
class CourseResultEntry {
  final Course _course;
  final AcademicResult? _result;

  CourseResultEntry({required Course course, AcademicResult? result})
      : _course = course,
        _result = result;

  Course get course => _course;
  AcademicResult? get result => _result;
}

/// Comprehensive academic transcript / report for a single student.
class StudentAcademicReport {
  final Student _student;
  final List<CourseResultEntry> _entries;

  StudentAcademicReport({
    required Student student,
    required List<CourseResultEntry> entries,
  })  : _student = student,
        _entries = List.unmodifiable(entries);

  Student get student => _student;
  List<CourseResultEntry> get entries => _entries;

  List<AcademicResult> get recordedResults => _entries
      .where((e) => e.result != null)
      .map((e) => e.result!)
      .toList();

  double get averageScore {
    final results = recordedResults;
    if (results.isEmpty) return 0.0;
    final sum = results.fold<double>(0.0, (acc, r) => acc + r.totalScore);
    return double.parse((sum / results.length).toStringAsFixed(2));
  }

  double get gpa {
    final gradedEntries = _entries.where((e) => e.result != null).toList();
    if (gradedEntries.isEmpty) return 0.0;
    var weightedPoints = 0.0;
    var totalCredits = 0;
    for (final entry in gradedEntries) {
      weightedPoints += entry.result!.gradePoint * entry.course.credits;
      totalCredits += entry.course.credits;
    }
    if (totalCredits == 0) return 0.0;
    return double.parse((weightedPoints / totalCredits).toStringAsFixed(2));
  }
}

/// Full student profile bundling personal details, courses, attendance, and GPA.
class StudentProfile {
  final Student _student;
  final List<Course> _enrolledCourses;
  final AttendanceStats _overallAttendance;
  final StudentAcademicReport _academicReport;

  StudentProfile({
    required Student student,
    required List<Course> enrolledCourses,
    required AttendanceStats overallAttendance,
    required StudentAcademicReport academicReport,
  })  : _student = student,
        _enrolledCourses = List.unmodifiable(enrolledCourses),
        _overallAttendance = overallAttendance,
        _academicReport = academicReport;

  Student get student => _student;
  List<Course> get enrolledCourses => _enrolledCourses;
  AttendanceStats get overallAttendance => _overallAttendance;
  StudentAcademicReport get academicReport => _academicReport;
}

/// Enrollment report entry per course.
class CourseEnrollmentSummary {
  final Course _course;
  final Teacher? _teacher;
  final List<Student> _students;

  CourseEnrollmentSummary({
    required Course course,
    Teacher? teacher,
    required List<Student> students,
  })  : _course = course,
        _teacher = teacher,
        _students = List.unmodifiable(students);

  Course get course => _course;
  Teacher? get teacher => _teacher;
  List<Student> get students => _students;
  int get enrollmentCount => _students.length;
}

/// System-wide grade report entry.
class StudentGradeReportRow {
  final Student _student;
  final Course _course;
  final AcademicResult _result;

  StudentGradeReportRow({
    required Student student,
    required Course course,
    required AcademicResult result,
  })  : _student = student,
        _course = course,
        _result = result;

  Student get student => _student;
  Course get course => _course;
  AcademicResult get result => _result;
}

/// Aggregated grade distribution report across the institution.
class GradeReport {
  final List<StudentGradeReportRow> _rows;
  final Map<String, int> _gradeDistribution;
  final double _overallAverage;

  GradeReport({
    required List<StudentGradeReportRow> rows,
    required Map<String, int> gradeDistribution,
    required double overallAverage,
  })  : _rows = List.unmodifiable(rows),
        _gradeDistribution = Map.unmodifiable(gradeDistribution),
        _overallAverage = overallAverage;

  List<StudentGradeReportRow> get rows => _rows;
  Map<String, int> get gradeDistribution => _gradeDistribution;
  double get overallAverage => _overallAverage;
}
