import '../api/api_client.dart';
import '../models/models.dart';
import '../utils/validators.dart';
import 'course_service.dart';
import 'student_service.dart';

/// Business logic for Attendance Management (`/attendance`) and
/// attendance percentage calculations.
class AttendanceService {
  final ApiClient _api;
  final StudentService _studentService;
  final CourseService _courseService;

  AttendanceService(
    this._api, {
    required StudentService studentService,
    required CourseService courseService,
  })  : _studentService = studentService,
        _courseService = courseService;

  Future<List<AttendanceRecord>> getAllAttendance({
    String? studentId,
    String? courseId,
    String? date,
  }) async {
    final query = <String, String>{};
    if (studentId != null && studentId.trim().isNotEmpty) {
      query['studentId'] = studentId.trim();
    }
    if (courseId != null && courseId.trim().isNotEmpty) {
      query['courseId'] = courseId.trim();
    }
    if (date != null && date.trim().isNotEmpty) {
      query['date'] = date.trim();
    }

    final items = await _api.getList(
      '/attendance',
      queryParameters: query.isEmpty ? null : query,
    );
    return items.map(AttendanceRecord.fromJson).toList();
  }

  Future<AttendanceRecord> getAttendanceById(String id) async {
    final cleanId = Validators.requireNonEmpty(id, 'Attendance ID');
    final data = await _api.getObject('/attendance/$cleanId');
    return AttendanceRecord.fromJson(data);
  }

  Future<AttendanceRecord> recordAttendance({
    required String studentId,
    required String courseId,
    required String date,
    required AttendanceStatus status,
    String remarks = '',
  }) async {
    final cleanStudentId = Validators.requireNonEmpty(studentId, 'Student ID');
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');
    final validDate = Validators.validateDate(date, fieldName: 'Attendance date');

    final data = await _api.postObject(
      '/attendance',
      body: {
        'studentId': cleanStudentId,
        'courseId': cleanCourseId,
        'date': validDate,
        'status': status.value,
        'remarks': remarks.trim(),
      },
    );
    return AttendanceRecord.fromJson(data);
  }

  Future<AttendanceRecord> updateAttendance({
    required String id,
    AttendanceStatus? status,
    String? date,
    String? remarks,
  }) async {
    final cleanId = Validators.requireNonEmpty(id, 'Attendance ID');
    final body = <String, dynamic>{};
    if (status != null) {
      body['status'] = status.value;
    }
    if (date != null && date.trim().isNotEmpty) {
      body['date'] = Validators.validateDate(date, fieldName: 'Attendance date');
    }
    if (remarks != null) {
      body['remarks'] = remarks.trim();
    }

    final data = await _api.putObject('/attendance/$cleanId', body: body);
    return AttendanceRecord.fromJson(data);
  }

  Future<List<AttendanceRecord>> getAttendanceByCourse(String courseId) async {
    final cleanCourseId = Validators.requireNonEmpty(courseId, 'Course ID');
    await _courseService.getCourseById(cleanCourseId);
    final records = await getAllAttendance(courseId: cleanCourseId);
    records.sort((a, b) {
      final dateCmp = b.date.compareTo(a.date);
      return dateCmp != 0 ? dateCmp : a.studentId.compareTo(b.studentId);
    });
    return records;
  }

  /// Calculates attendance percentage and status breakdown for a student,
  /// optionally filtered to a single [courseId].
  Future<AttendanceStats> calculateStudentAttendancePercentage({
    required String studentId,
    String? courseId,
  }) async {
    final student = await _studentService.getStudentById(studentId);
    Course? course;
    if (courseId != null && courseId.trim().isNotEmpty) {
      course = await _courseService.getCourseById(courseId);
    }

    final records = await getAllAttendance(
      studentId: student.id,
      courseId: course?.id,
    );

    return computeStatsFromRecords(
      student: student,
      records: records,
      course: course,
    );
  }

  /// Pure computation helper converting [records] into [AttendanceStats].
  static AttendanceStats computeStatsFromRecords({
    required Student student,
    required List<AttendanceRecord> records,
    Course? course,
  }) {
    var present = 0;
    var late = 0;
    var absent = 0;
    var excused = 0;

    for (final rec in records) {
      switch (rec.status) {
        case AttendanceStatus.present:
          present++;
        case AttendanceStatus.late:
          late++;
        case AttendanceStatus.absent:
          absent++;
        case AttendanceStatus.excused:
          excused++;
      }
    }

    return AttendanceStats(
      studentId: student.id,
      studentName: student.name,
      courseId: course?.id,
      courseLabel: course != null ? '${course.code} - ${course.title}' : 'All Courses',
      totalSessions: records.length,
      presentCount: present,
      lateCount: late,
      absentCount: absent,
      excusedCount: excused,
    );
  }
}
