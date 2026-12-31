import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/validators.dart';

/// Business logic for Teacher Management (`/teachers`).
class TeacherService {
  final ApiClient _api;

  TeacherService(this._api);

  Future<List<Teacher>> getAllTeachers() async {
    final items = await _api.getList('/teachers');
    return items.map(Teacher.fromJson).toList();
  }

  Future<Teacher> getTeacherById(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Teacher ID');
    final data = await _api.getObject('/teachers/$cleanId');
    return Teacher.fromJson(data);
  }

  Future<Teacher> createTeacher({
    required String employeeCode,
    required String name,
    required String email,
    required String phone,
    required String department,
    required String specialization,
  }) async {
    final code = Validators.validateCode(employeeCode, 'Employee code');
    final cleanName = Validators.requireNonEmpty(name, 'Teacher name');
    final cleanEmail = Validators.validateEmail(email);
    final cleanPhone = Validators.validatePhone(phone);
    final cleanDept = Validators.requireNonEmpty(department, 'Department');
    final cleanSpec =
        Validators.requireNonEmpty(specialization, 'Specialization');

    final data = await _api.postObject(
      '/teachers',
      body: {
        'employeeCode': code,
        'name': cleanName,
        'email': cleanEmail,
        'phone': cleanPhone,
        'department': cleanDept,
        'specialization': cleanSpec,
      },
    );
    return Teacher.fromJson(data);
  }

  Future<Teacher> updateTeacher({
    required String id,
    required String employeeCode,
    required String name,
    required String email,
    required String phone,
    required String department,
    required String specialization,
  }) async {
    final cleanId = Validators.requireNonEmpty(id, 'Teacher ID');
    final payload = Teacher(
      id: cleanId,
      employeeCode: employeeCode,
      name: name,
      email: email,
      phone: phone,
      department: department,
      specialization: specialization,
    );
    final data = await _api.putObject(
      '/teachers/$cleanId',
      body: payload.toJson(),
    );
    return Teacher.fromJson(data);
  }

  Future<void> deleteTeacher(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Teacher ID');
    await _api.delete('/teachers/$cleanId');
  }
}
