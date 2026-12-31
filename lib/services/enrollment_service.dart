import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'course_service.dart';
import 'student_service.dart';

/// Business logic for Enrollment Management (`/enrollments`),
/// including duplicate enrollment prevention and lookups by course or student.
class EnrollmentService {
  final ApiClient _api;
  final StudentService _studentService;
  final CourseService _courseService;

  EnrollmentService(
    this._api, {
    required StudentService studentService,
    required CourseService courseService,
  })  : _studentService = studentService,
        _courseService = courseService;

  Future<List<Enrollment>> getAllEnrollments({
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
      '/enrollments',
      queryParameters: query.isEmpty ? null : query,
    );
    return items.map(Enrollment.fromJson).toList();
  }

  /// Enrolls a student in a course after verifying there is no duplicate enrollment.
  Future<Enrollment> enrollStudent({
    required String studentId,
    required String courseId,
    String? enrolledDate,
  }) async {
    final cleanStudentId = Validators.requireNonEmpty(studentId, 'Student ID');
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');
    final validDate = enrolledDate != null && enrolledDate.trim().isNotEmpty
        ? Validators.validateDate(enrolledDate, fieldName: 'Enrolled date')
        : Validators.todayIso();

    // Client-side duplicate check (also enforced server-side with HTTP 409)
    final existing = await getAllEnrollments(
      studentId: cleanStudentId,
      courseId: cleanCourseId,
    );
    if (existing.any((e) => e.status != 'dropped')) {
      throw DuplicateRecordException(
        'Student "$cleanStudentId" is already enrolled in course "$cleanCourseId".',
      );
    }

    final data = await _api.postObject(
      '/enrollments',
      body: {
        'studentId': cleanStudentId,
        'courseId': cleanCourseId,
        'enrolledDate': validDate,
        'status': 'active',
      },
    );
    return Enrollment.fromJson(data);
  }

  /// Returns all students currently enrolled in [courseId].
  Future<List<Student>> getStudentsEnrolledInCourse(String courseId) async {
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');
    // Verify course exists first
    await _courseService.getCourseById(cleanCourseId);

    final enrollments = await getAllEnrollments(courseId: cleanCourseId);
    final activeIds = enrollments
        .where((e) => e.status != 'dropped')
        .map((e) => e.studentId)
        .toSet();
    if (activeIds.isEmpty) return [];

    final allStudents = await _studentService.getAllStudents();
    return allStudents.where((s) => activeIds.contains(s.id)).toList();
  }

  /// Returns all courses enrolled by [studentId].
  Future<List<Course>> getCoursesEnrolledByStudent(String studentId) async {
    final cleanStudentId = Validators.requireNonEmpty(studentId, 'Student ID');
    // Verify student exists first
    await _studentService.getStudentById(cleanStudentId);

    final enrollments = await getAllEnrollments(studentId: cleanStudentId);
    final activeCourseIds = enrollments
        .where((e) => e.status != 'dropped')
        .map((e) => e.courseId)
        .toSet();
    if (activeCourseIds.isEmpty) return [];

    final allCourses = await _courseService.getAllCourses();
    return allCourses.where((c) => activeCourseIds.contains(c.id)).toList();
  }

  Future<void> removeEnrollment(String enrollmentId) async {
    final cleanId = Validators.requireNonEmpty(enrollmentId, 'Enrollment ID');
    await _api.delete('/enrollments/$cleanId');
  }

  /// Finds and removes the enrollment linking [studentId] and [courseId].
  Future<void> removeEnrollmentByPair({
    required String studentId,
    required String courseId,
  }) async {
    final cleanStudentId = Validators.requireNonEmpty(studentId, 'Student ID');
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');
    final matches = await getAllEnrollments(
      studentId: cleanStudentId,
      courseId: cleanCourseId,
    );
    if (matches.isEmpty) {
      throw NotFoundException(
        'No enrollment found for student "$cleanStudentId" in course "$cleanCourseId".',
      );
    }
    await removeEnrollment(matches.first.id);
  }
}
