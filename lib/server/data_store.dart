import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../models/models.dart';
import '../utils/exceptions.dart';
import '../utils/validators.dart';

/// Internal record pairing a [UserAccount] with its salted password hash.
class StoredUser {
  UserAccount account;
  String salt;
  String passwordHash;

  StoredUser({
    required this.account,
    required this.salt,
    required this.passwordHash,
  });

  Map<String, dynamic> toStorageJson() => {
        'account': account.toJson(),
        'salt': salt,
        'passwordHash': passwordHash,
      };

  factory StoredUser.fromStorageJson(Map<String, dynamic> json) => StoredUser(
        account: UserAccount.fromJson(
          Map<String, dynamic>.from(json['account'] as Map),
        ),
        salt: json['salt'] as String,
        passwordHash: json['passwordHash'] as String,
      );
}

/// JSON-backed data store for the built-in REST API server.
///
/// When [storagePath] is provided, changes are persisted automatically to disk.
/// When [storagePath] is null, runs purely in-memory (ideal for tests).
class DataStore {
  final String? _storagePath;
  final Random _random = Random.secure();

  final Map<String, StoredUser> users = {};
  final Map<String, Student> students = {};
  final Map<String, Teacher> teachers = {};
  final Map<String, Course> courses = {};
  final Map<String, Enrollment> enrollments = {};
  final Map<String, AttendanceRecord> attendance = {};
  final Map<String, AcademicResult> results = {};
  final Map<String, String> activeTokens = {};

  final Map<String, int> _counters = {
    'USR': 0,
    'STU': 0,
    'TCH': 0,
    'CRS': 0,
    'ENR': 0,
    'ATT': 0,
    'RES': 0,
  };

  DataStore({String? storagePath}) : _storagePath = storagePath {
    if (!_loadFromDisk()) {
      _seedDefaultData();
      save();
    }
  }

  String nextId(String prefix) {
    final next = (_counters[prefix] ?? 0) + 1;
    _counters[prefix] = next;
    return '$prefix-$next';
  }

  String generateSalt() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String hashPassword(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }

  String issueToken(String userId) {
    final bytes = List<int>.generate(32, (_) => _random.nextInt(256));
    final token = base64UrlEncode(bytes);
    activeTokens[token] = userId;
    return token;
  }

  void revokeToken(String token) {
    activeTokens.remove(token);
  }

  UserAccount? authenticateToken(String token) {
    final userId = activeTokens[token];
    if (userId == null) return null;
    return users[userId]?.account;
  }

  StoredUser? authenticateCredentials(String username, String password) {
    final normalized = username.trim().toLowerCase();
    for (final stored in users.values) {
      if (stored.account.username == normalized) {
        final computed = hashPassword(password, stored.salt);
        if (computed == stored.passwordHash) {
          return stored;
        }
        return null;
      }
    }
    return null;
  }

  bool usernameExists(String username, {String? excludeId}) {
    final normalized = username.trim().toLowerCase();
    return users.values.any(
      (u) => u.account.username == normalized && u.account.id != excludeId,
    );
  }

  bool studentCodeExists(String code, {String? excludeId}) {
    final normalized = code.trim().toUpperCase();
    return students.values.any(
      (s) => s.studentCode == normalized && s.id != excludeId,
    );
  }

  bool studentEmailExists(String email, {String? excludeId}) {
    final normalized = email.trim().toLowerCase();
    return students.values.any(
      (s) => s.email == normalized && s.id != excludeId,
    );
  }

  bool teacherCodeExists(String code, {String? excludeId}) {
    final normalized = code.trim().toUpperCase();
    return teachers.values.any(
      (t) => t.employeeCode == normalized && t.id != excludeId,
    );
  }

  bool teacherEmailExists(String email, {String? excludeId}) {
    final normalized = email.trim().toLowerCase();
    return teachers.values.any(
      (t) => t.email == normalized && t.id != excludeId,
    );
  }

  bool courseCodeExists(String code, {String? excludeId}) {
    final normalized = code.trim().toUpperCase();
    return courses.values.any(
      (c) => c.code == normalized && c.id != excludeId,
    );
  }

  bool isEnrolled(String studentId, String courseId) {
    return enrollments.values.any(
      (e) =>
          e.studentId == studentId &&
          e.courseId == courseId &&
          e.status != 'dropped',
    );
  }

  bool attendanceExists(
    String studentId,
    String courseId,
    String date, {
    String? excludeId,
  }) {
    return attendance.values.any(
      (a) =>
          a.studentId == studentId &&
          a.courseId == courseId &&
          a.date == date &&
          a.id != excludeId,
    );
  }

  AcademicResult? findResult(String studentId, String courseId) {
    for (final result in results.values) {
      if (result.studentId == studentId && result.courseId == courseId) {
        return result;
      }
    }
    return null;
  }

  void save() {
    if (_storagePath == null) return;
    final file = File(_storagePath);
    file.parent.createSync(recursive: true);

    final payload = {
      'counters': _counters,
      'users': users.values.map((u) => u.toStorageJson()).toList(),
      'students': students.values.map((s) => s.toJson()).toList(),
      'teachers': teachers.values.map((t) => t.toJson()).toList(),
      'courses': courses.values.map((c) => c.toJson()).toList(),
      'enrollments': enrollments.values.map((e) => e.toJson()).toList(),
      'attendance': attendance.values.map((a) => a.toJson()).toList(),
      'results': results.values.map((r) => r.toJson()).toList(),
    };

    const encoder = JsonEncoder.withIndent('  ');
    file.writeAsStringSync(encoder.convert(payload));
  }

  bool _loadFromDisk() {
    if (_storagePath == null) return false;
    final file = File(_storagePath);
    if (!file.existsSync()) return false;

    try {
      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

      final savedCounters = raw['counters'] as Map<String, dynamic>?;
      if (savedCounters != null) {
        for (final entry in savedCounters.entries) {
          _counters[entry.key] = (entry.value as num).toInt();
        }
      }

      for (final item in (raw['users'] as List<dynamic>? ?? const [])) {
        final stored = StoredUser.fromStorageJson(
          Map<String, dynamic>.from(item as Map),
        );
        users[stored.account.id] = stored;
      }
      for (final item in (raw['students'] as List<dynamic>? ?? const [])) {
        final s = Student.fromJson(Map<String, dynamic>.from(item as Map));
        students[s.id] = s;
      }
      for (final item in (raw['teachers'] as List<dynamic>? ?? const [])) {
        final t = Teacher.fromJson(Map<String, dynamic>.from(item as Map));
        teachers[t.id] = t;
      }
      for (final item in (raw['courses'] as List<dynamic>? ?? const [])) {
        final c = Course.fromJson(Map<String, dynamic>.from(item as Map));
        courses[c.id] = c;
      }
      for (final item in (raw['enrollments'] as List<dynamic>? ?? const [])) {
        final e = Enrollment.fromJson(Map<String, dynamic>.from(item as Map));
        enrollments[e.id] = e;
      }
      for (final item in (raw['attendance'] as List<dynamic>? ?? const [])) {
        final a = AttendanceRecord.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
        attendance[a.id] = a;
      }
      for (final item in (raw['results'] as List<dynamic>? ?? const [])) {
        final r = AcademicResult.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
        results[r.id] = r;
      }
      return users.isNotEmpty;
    } on Object {
      return false;
    }
  }

  void _addSeedUser({
    required String username,
    required String password,
    required UserRole role,
    required String displayName,
    required String email,
    String? linkedPersonId,
  }) {
    final id = nextId('USR');
    final salt = generateSalt();
    users[id] = StoredUser(
      account: UserAccount(
        id: id,
        username: username,
        role: role,
        displayName: displayName,
        email: email,
        linkedPersonId: linkedPersonId,
      ),
      salt: salt,
      passwordHash: hashPassword(password, salt),
    );
  }

  void _seedDefaultData() {
    // 1. Teachers
    final t1 = Teacher(
      id: nextId('TCH'),
      employeeCode: 'TCH001',
      name: 'Prof. Marcus Chen',
      email: 'm.chen@academy.edu',
      phone: '+1-555-0101',
      department: 'Computer Science',
      specialization: 'Algorithms & Systems',
    );
    final t2 = Teacher(
      id: nextId('TCH'),
      employeeCode: 'TCH002',
      name: 'Dr. Sofia Patel',
      email: 's.patel@academy.edu',
      phone: '+1-555-0102',
      department: 'Mathematics',
      specialization: 'Applied Statistics',
    );
    final t3 = Teacher(
      id: nextId('TCH'),
      employeeCode: 'TCH003',
      name: 'Prof. Daniel Brooks',
      email: 'd.brooks@academy.edu',
      phone: '+1-555-0103',
      department: 'Software Engineering',
      specialization: 'Distributed Systems',
    );
    for (final t in [t1, t2, t3]) {
      teachers[t.id] = t;
    }

    // 2. Students
    final s1 = Student(
      id: nextId('STU'),
      studentCode: 'STU001',
      name: 'Alice Johnson',
      email: 'alice.johnson@student.academy.edu',
      phone: '+1-555-0201',
      major: 'Computer Science',
      yearLevel: 2,
      enrollmentDate: '2025-09-01',
    );
    final s2 = Student(
      id: nextId('STU'),
      studentCode: 'STU002',
      name: 'Bob Williams',
      email: 'bob.williams@student.academy.edu',
      phone: '+1-555-0202',
      major: 'Software Engineering',
      yearLevel: 3,
      enrollmentDate: '2024-09-01',
    );
    final s3 = Student(
      id: nextId('STU'),
      studentCode: 'STU003',
      name: 'Clara Nguyen',
      email: 'clara.nguyen@student.academy.edu',
      phone: '+1-555-0203',
      major: 'Data Science',
      yearLevel: 1,
      enrollmentDate: '2026-09-01',
    );
    final s4 = Student(
      id: nextId('STU'),
      studentCode: 'STU004',
      name: 'David Kim',
      email: 'david.kim@student.academy.edu',
      phone: '+1-555-0204',
      major: 'Computer Science',
      yearLevel: 2,
      enrollmentDate: '2025-09-01',
    );
    for (final s in [s1, s2, s3, s4]) {
      students[s.id] = s;
    }

    // 3. User Accounts (Admin, Teachers, Students)
    _addSeedUser(
      username: 'admin',
      password: 'admin123',
      role: UserRole.admin,
      displayName: 'Dr. Elena Vance',
      email: 'admin@academy.edu',
    );
    _addSeedUser(
      username: 'teacher1',
      password: 'teacher123',
      role: UserRole.teacher,
      displayName: t1.name,
      email: t1.email,
      linkedPersonId: t1.id,
    );
    _addSeedUser(
      username: 'teacher2',
      password: 'teacher123',
      role: UserRole.teacher,
      displayName: t2.name,
      email: t2.email,
      linkedPersonId: t2.id,
    );
    _addSeedUser(
      username: 'student1',
      password: 'student123',
      role: UserRole.student,
      displayName: s1.name,
      email: s1.email,
      linkedPersonId: s1.id,
    );
    _addSeedUser(
      username: 'student2',
      password: 'student123',
      role: UserRole.student,
      displayName: s2.name,
      email: s2.email,
      linkedPersonId: s2.id,
    );

    // 4. Courses
    final c1 = Course(
      id: nextId('CRS'),
      code: 'CS101',
      title: 'Introduction to Programming',
      description: 'Fundamentals of programming, Dart, and problem solving.',
      credits: 3,
      teacherId: t1.id,
    );
    final c2 = Course(
      id: nextId('CRS'),
      code: 'CS201',
      title: 'Data Structures & Algorithms',
      description: 'Core data structures, complexity analysis, and sorting.',
      credits: 4,
      teacherId: t1.id,
    );
    final c3 = Course(
      id: nextId('CRS'),
      code: 'MATH201',
      title: 'Probability & Statistics',
      description: 'Statistical inference, distributions, and hypothesis tests.',
      credits: 3,
      teacherId: t2.id,
    );
    final c4 = Course(
      id: nextId('CRS'),
      code: 'SE301',
      title: 'Software Architecture',
      description: 'Modular design, REST APIs, and layered architecture.',
      credits: 3,
      teacherId: t3.id,
    );
    for (final c in [c1, c2, c3, c4]) {
      courses[c.id] = c;
    }

    // 5. Enrollments
    final seedEnrollments = [
      (s1.id, c1.id, '2026-09-02'),
      (s1.id, c2.id, '2026-09-02'),
      (s1.id, c3.id, '2026-09-03'),
      (s2.id, c1.id, '2026-09-02'),
      (s2.id, c4.id, '2026-09-04'),
      (s3.id, c1.id, '2026-09-02'),
      (s3.id, c3.id, '2026-09-03'),
      (s4.id, c2.id, '2026-09-02'),
      (s4.id, c4.id, '2026-09-04'),
    ];
    for (final (stuId, crsId, date) in seedEnrollments) {
      final enr = Enrollment(
        id: nextId('ENR'),
        studentId: stuId,
        courseId: crsId,
        enrolledDate: date,
      );
      enrollments[enr.id] = enr;
    }

    // 6. Attendance Records
    final seedAttendance = [
      (s1.id, c1.id, '2026-09-07', AttendanceStatus.present, ''),
      (s1.id, c1.id, '2026-09-09', AttendanceStatus.present, ''),
      (s1.id, c1.id, '2026-09-11', AttendanceStatus.late, 'Arrived 5 min late'),
      (s1.id, c2.id, '2026-09-08', AttendanceStatus.present, ''),
      (s1.id, c2.id, '2026-09-10', AttendanceStatus.present, ''),
      (s2.id, c1.id, '2026-09-07', AttendanceStatus.present, ''),
      (s2.id, c1.id, '2026-09-09', AttendanceStatus.absent, 'Unexcused'),
      (s2.id, c1.id, '2026-09-11', AttendanceStatus.present, ''),
      (s3.id, c1.id, '2026-09-07', AttendanceStatus.present, ''),
      (s3.id, c1.id, '2026-09-09', AttendanceStatus.excused, 'Medical note'),
      (s3.id, c3.id, '2026-09-08', AttendanceStatus.present, ''),
      (s4.id, c2.id, '2026-09-08', AttendanceStatus.present, ''),
      (s4.id, c2.id, '2026-09-10', AttendanceStatus.absent, ''),
    ];
    for (final (stuId, crsId, date, status, remarks) in seedAttendance) {
      final rec = AttendanceRecord(
        id: nextId('ATT'),
        studentId: stuId,
        courseId: crsId,
        date: date,
        status: status,
        remarks: remarks,
      );
      attendance[rec.id] = rec;
    }

    // 7. Academic Results
    final seedResults = [
      (s1.id, c1.id, 95.0, 91.0, 94.0), // Total 93.30 -> A
      (s1.id, c2.id, 88.0, 84.0, 90.0), // Total 87.80 -> B
      (s1.id, c3.id, 92.0, 89.0, 93.0), // Total 91.60 -> A
      (s2.id, c1.id, 82.0, 78.0, 85.0), // Total 82.30 -> B
      (s2.id, c4.id, 76.0, 72.0, 74.0), // Total 73.80 -> C
      (s3.id, c1.id, 90.0, 94.0, 96.0), // Total 94.20 -> A
      (s3.id, c3.id, 70.0, 65.0, 62.0), // Total 64.50 -> D
      (s4.id, c2.id, 55.0, 52.0, 58.0), // Total 55.60 -> F
    ];
    for (final (stuId, crsId, assign, mid, fin) in seedResults) {
      final res = AcademicResult(
        id: nextId('RES'),
        studentId: stuId,
        courseId: crsId,
        assignmentScore: assign,
        midtermScore: mid,
        finalScore: fin,
      );
      results[res.id] = res;
    }
  }

  /// Validates that an ID exists in [collection], otherwise throws [NotFoundException].
  T requireEntity<T>(Map<String, T> collection, String id, String label) {
    final trimmed = Validators.requireNonEmpty(id, '$label ID');
    final entity = collection[trimmed];
    if (entity == null) {
      throw NotFoundException('$label with ID "$trimmed" was not found.');
    }
    return entity;
  }
}
