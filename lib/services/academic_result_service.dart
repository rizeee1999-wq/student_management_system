import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/validators.dart';
import 'course_service.dart';
import 'enrollment_service.dart';
import 'student_service.dart';

/// Business logic for Academic Results (`/results`), score entry,
/// total score calculation, A-F grading, and student academic reports.
class AcademicResultService {
  final ApiClient _api;
  final StudentService _studentService;
  final CourseService _courseService;
  final EnrollmentService _enrollmentService;

  AcademicResultService(
    this._api, {
    required StudentService studentService,
    required CourseService courseService,
    required EnrollmentService enrollmentService,
  })  : _studentService = studentService,
        _courseService = courseService,
        _enrollmentService = enrollmentService;

  Future<List<AcademicResult>> getAllResults({
    String? studentId,
    String? courseId,
  }) async {
    final query = <String, String>{};
    if (studentId != null && studentId.trim().isNotEmpty) {
      query['studentId'] = studentId.trim();
    }
    if (courseId != null && courseId.trim().isNotEmpty) {
      query['courseId'] = courseId.trim();
    }
    final items = await _api.getList(
      '/results',
      queryParameters: query.isEmpty ? null : query,
    );
    return items.map(AcademicResult.fromJson).toList();
  }

  /// Creates or updates a student's academic result record for a course.
  /// Only non-null scores are overwritten when updating an existing record.
  Future<AcademicResult> recordScores({
    required String studentId,
    required String courseId,
    double? assignmentScore,
    double? midtermScore,
    double? finalScore,
  }) async {
    final cleanStudentId = Validators.requireNonEmpty(studentId, 'Student ID');
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');

    if (assignmentScore != null) {
      Validators.validateScore(assignmentScore, fieldName: 'Assignment score');
    }
    if (midtermScore != null) {
      Validators.validateScore(midtermScore, fieldName: 'Midterm exam score');
    }
    if (finalScore != null) {
      Validators.validateScore(finalScore, fieldName: 'Final exam score');
    }

    final existingList = await getAllResults(
      studentId: cleanStudentId,
      courseId: cleanCourseId,
    );

    if (existingList.isNotEmpty) {
      final existing = existingList.first;
      final body = <String, dynamic>{};
      if (assignmentScore != null) body['assignmentScore'] = assignmentScore;
      if (midtermScore != null) body['midtermScore'] = midtermScore;
      if (finalScore != null) body['finalScore'] = finalScore;

      final updated = await _api.putObject('/results/${existing.id}', body: body);
      return AcademicResult.fromJson(updated);
    }

    final created = await _api.postObject(
      '/results',
      body: {
        'studentId': cleanStudentId,
        'courseId': cleanCourseId,
        'assignmentScore': assignmentScore,
        'midtermScore': midtermScore,
        'finalScore': finalScore,
      },
    );
    return AcademicResult.fromJson(created);
  }

  Future<AcademicResult> recordAssignmentScore({
    required String studentId,
    required String courseId,
    required double score,
  }) =>
      recordScores(
        studentId: studentId,
        courseId: courseId,
        assignmentScore: score,
      );

  Future<AcademicResult> recordMidtermScore({
    required String studentId,
    required String courseId,
    required double score,
  }) =>
      recordScores(
        studentId: studentId,
        courseId: courseId,
        midtermScore: score,
      );

  Future<AcademicResult> recordFinalScore({
    required String studentId,
    required String courseId,
    required double score,
  }) =>
      recordScores(
        studentId: studentId,
        courseId: courseId,
        finalScore: score,
      );

  /// Generates a complete academic report for [studentId] across all enrolled
  /// courses and any recorded results, including total scores, A-F grades, and GPA.
  Future<StudentAcademicReport> getStudentAcademicReport(
    String studentId,
  ) async {
    final student = await _studentService.getStudentById(studentId);
    final enrolledCourses =
        await _enrollmentService.getCoursesEnrolledByStudent(student.id);
    final results = await getAllResults(studentId: student.id);
    final allCourses = await _courseService.getAllCourses();

    final courseById = {for (final c in allCourses) c.id: c};
    final resultByCourseId = {for (final r in results) r.courseId: r};

    final seenCourseIds = <String>{};
    final entries = <CourseResultEntry>[];

    for (final course in enrolledCourses) {
      seenCourseIds.add(course.id);
      entries.add(
        CourseResultEntry(
          course: course,
          result: resultByCourseId[course.id],
        ),
      );
    }

    for (final result in results) {
      if (!seenCourseIds.contains(result.courseId)) {
        final course = courseById[result.courseId];
        if (course != null) {
          entries.add(CourseResultEntry(course: course, result: result));
        }
      }
    }

    return StudentAcademicReport(student: student, entries: entries);
  }
}
