import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/validators.dart';

/// Business logic for Course Management (`/courses`), including assigning teachers.
class CourseService {
  final ApiClient _api;

  CourseService(this._api);

  Future<List<Course>> getAllCourses({String? teacherId}) async {
    final items = await _api.getList(
      '/courses',
      queryParameters: teacherId != null && teacherId.trim().isNotEmpty
          ? {'teacherId': teacherId.trim()}
          : null,
    );
    return items.map(Course.fromJson).toList();
  }

  Future<Course> getCourseById(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Course ID');
    final data = await _api.getObject('/courses/$cleanId');
    return Course.fromJson(data);
  }

  Future<Course> createCourse({
    required String code,
    required String title,
    String description = '',
    required int credits,
    String? teacherId,
  }) async {
    final validCode = Validators.validateCode(code, 'Course code');
    final validTitle = Validators.requireNonEmpty(title, 'Course title');
    final validCredits = Validators.validateCredits(credits);

    final data = await _api.postObject(
      '/courses',
      body: {
        'code': validCode,
        'title': validTitle,
        'description': description.trim(),
        'credits': validCredits,
        'teacherId':
            teacherId?.trim().isEmpty == true ? null : teacherId?.trim(),
      },
    );
    return Course.fromJson(data);
  }

  Future<Course> updateCourse({
    required String id,
    required String code,
    required String title,
    required String description,
    required int credits,
    String? teacherId,
  }) async {
    final cleanId = Validators.requireNonEmpty(id, 'Course ID');
    final payload = Course(
      id: cleanId,
      code: code,
      title: title,
      description: description,
      credits: credits,
      teacherId: teacherId,
    );
    final data = await _api.putObject(
      '/courses/$cleanId',
      body: payload.toJson(),
    );
    return Course.fromJson(data);
  }

  /// Assigns (or unassigns when [teacherId] is null) a teacher to a course.
  Future<Course> assignTeacher({
    required String courseId,
    required String? teacherId,
  }) async {
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');
    final data = await _api.putObject(
      '/courses/$cleanCourseId',
      body: {
        'teacherId':
            teacherId?.trim().isEmpty == true ? null : teacherId?.trim(),
      },
    );
    return Course.fromJson(data);
  }

  Future<void> deleteCourse(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Course ID');
    await _api.delete('/courses/$cleanId');
  }
}
