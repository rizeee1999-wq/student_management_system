import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/validators.dart';

/// Business logic for Student Management (`/students`).
class StudentService {
  final ApiClient _api;

  StudentService(this._api);

  Future<List<Student>> getAllStudents() async {
    final items = await _api.getList('/students');
    return items.map(Student.fromJson).toList();
  }

  Future<Student> getStudentById(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Student ID');
    final data = await _api.getObject('/students/$cleanId');
    return Student.fromJson(data);
  }

  /// Searches students by ID, student code, name, or major.
  Future<List<Student>> searchStudents(String query) async {
    final cleanQuery = Validators.requireNonEmpty(query, 'Search query');
    final items = await _api.getList(
      '/students',
      queryParameters: {'q': cleanQuery},
    );
    return items.map(Student.fromJson).toList();
  }

  Future<Student> createStudent({
    required String studentCode,
    required String name,
    required String email,
    required String phone,
    required String major,
    required int yearLevel,
    String? enrollmentDate,
  }) async {
    final code = Validators.validateCode(studentCode, 'Student code');
    final cleanName = Validators.requireNonEmpty(name, 'Student name');
    final cleanEmail = Validators.validateEmail(email);
    final cleanPhone = Validators.validatePhone(phone);
    final cleanMajor = Validators.requireNonEmpty(major, 'Major');
    final validYear = Validators.validateYearLevel(yearLevel);
    final validDate = enrollmentDate != null && enrollmentDate.trim().isNotEmpty
        ? Validators.validateDate(enrollmentDate, fieldName: 'Enrollment date')
        : Validators.todayIso();

    final data = await _api.postObject(
      '/students',
      body: {
        'studentCode': code,
        'name': cleanName,
        'email': cleanEmail,
        'phone': cleanPhone,
        'major': cleanMajor,
        'yearLevel': validYear,
        'enrollmentDate': validDate,
      },
    );
    return Student.fromJson(data);
  }

  Future<Student> updateStudent({
    required String id,
    required String studentCode,
    required String name,
    required String email,
    required String phone,
    required String major,
    required int yearLevel,
    required String enrollmentDate,
  }) async {
    final cleanId = Validators.requireNonEmpty(id, 'Student ID');
    final payload = Student(
      id: cleanId,
      studentCode: studentCode,
      name: name,
      email: email,
      phone: phone,
      major: major,
      yearLevel: yearLevel,
      enrollmentDate: enrollmentDate,
    );
    final data = await _api.putObject(
      '/students/$cleanId',
      body: payload.toJson(),
    );
    return Student.fromJson(data);
  }

  Future<void> deleteStudent(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Student ID');
    await _api.delete('/students/$cleanId');
  }
}
