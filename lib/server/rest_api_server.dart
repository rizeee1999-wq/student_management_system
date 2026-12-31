import 'dart:convert';
import 'dart:io';

import '../models/models.dart';
import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'data_store.dart';

/// Built-in REST API server supporting all Student Information Management System
/// resources with bearer-token authentication and role-based access control:
/// - `/health`
/// - `/auth/login`, `/auth/logout`, `/auth/me`, `/auth/users`
/// - `/students`
/// - `/teachers`
/// - `/courses`
/// - `/enrollments`
/// - `/attendance`
/// - `/results`
class RestApiServer {
  final DataStore _store;
  final String _host;
  final int _port;
  HttpServer? _httpServer;

  RestApiServer({
    DataStore? store,
    String host = '127.0.0.1',
    int port = 8080,
  })  : _store = store ?? DataStore(),
        _host = host,
        _port = port;

  DataStore get store => _store;
  int get port => _httpServer?.port ?? _port;
  String get baseUrl => 'http://$_host:$port';
  bool get isRunning => _httpServer != null;

  Future<void> start() async {
    _httpServer = await HttpServer.bind(_host, _port);
    _httpServer!.listen(_handleRequest);
  }

  Future<void> stop() async {
    await _httpServer?.close(force: true);
    _httpServer = null;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    request.response.headers
      ..set('Content-Type', 'application/json; charset=utf-8')
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
      ..set('Access-Control-Allow-Headers', 'Authorization, Content-Type');

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      return;
    }

    try {
      await _route(request);
    } on AuthenticationException catch (e) {
      await _sendJson(request.response, e.statusCode, {'error': e.message});
    } on NotFoundException catch (e) {
      await _sendJson(request.response, HttpStatus.notFound, {
        'error': e.message,
      });
    } on DuplicateRecordException catch (e) {
      await _sendJson(request.response, HttpStatus.conflict, {
        'error': e.message,
      });
    } on ValidationException catch (e) {
      await _sendJson(request.response, HttpStatus.badRequest, {
        'error': e.message,
      });
    } on ApiException catch (e) {
      await _sendJson(request.response, e.statusCode, {'error': e.message});
    } on AppException catch (e) {
      await _sendJson(request.response, HttpStatus.badRequest, {
        'error': e.message,
      });
    } catch (e) {
      await _sendJson(request.response, HttpStatus.internalServerError, {
        'error': 'Internal server error: $e',
      });
    }
  }

  Future<void> _route(HttpRequest request) async {
    final segments = request.uri.pathSegments
        .where((s) => s.isNotEmpty)
        .toList();
    final method = request.method.toUpperCase();

    if (segments.isEmpty || (segments.length == 1 && segments[0] == 'health')) {
      if (method != 'GET') {
        throw ApiException(
          'Method $method not allowed.',
          statusCode: HttpStatus.methodNotAllowed,
        );
      }
      await _sendJson(request.response, HttpStatus.ok, {
        'status': 'ok',
        'service': 'Student Information Management System API',
        'timestamp': DateTime.now().toIso8601String(),
      });
      return;
    }

    // Auth endpoints
    if (segments[0] == 'auth') {
      await _handleAuth(request, segments, method);
      return;
    }

    // All other endpoints require a valid bearer token
    final currentUser = _requireAuth(request);

    switch (segments[0]) {
      case 'students':
        await _handleStudents(request, segments, method, currentUser);
      case 'teachers':
        await _handleTeachers(request, segments, method, currentUser);
      case 'courses':
        await _handleCourses(request, segments, method, currentUser);
      case 'enrollments':
        await _handleEnrollments(request, segments, method, currentUser);
      case 'attendance':
        await _handleAttendance(request, segments, method, currentUser);
      case 'results':
        await _handleResults(request, segments, method, currentUser);
      default:
        throw NotFoundException('Unknown API endpoint: ${request.uri.path}');
    }
  }

  // ---------------------------------------------------------------------------
  // Authentication & User Role Management (/auth/*)
  // ---------------------------------------------------------------------------

  Future<void> _handleAuth(
    HttpRequest request,
    List<String> segments,
    String method,
  ) async {
    if (segments.length < 2) {
      throw NotFoundException('Unknown auth endpoint.');
    }

    final action = segments[1];

    if (action == 'login' && method == 'POST' && segments.length == 2) {
      final body = await _readJsonBody(request);
      final username =
          Validators.requireNonEmpty('${body['username'] ?? ''}', 'Username');
      final password =
          Validators.requireNonEmpty('${body['password'] ?? ''}', 'Password');

      final stored = _store.authenticateCredentials(username, password);
      if (stored == null) {
        throw AuthenticationException(
          'Invalid username or password.',
          statusCode: HttpStatus.unauthorized,
        );
      }

      final token = _store.issueToken(stored.account.id);
      await _sendJson(request.response, HttpStatus.ok, {
        'token': token,
        'user': stored.account.toJson(),
      });
      return;
    }

    if (action == 'logout' && method == 'POST' && segments.length == 2) {
      final token = _extractBearerToken(request);
      if (token == null || _store.authenticateToken(token) == null) {
        throw AuthenticationException(
          'Authentication required.',
          statusCode: HttpStatus.unauthorized,
        );
      }
      _store.revokeToken(token);
      await _sendJson(request.response, HttpStatus.ok, {
        'message': 'Logged out successfully.',
      });
      return;
    }

    if (action == 'me' && method == 'GET' && segments.length == 2) {
      final user = _requireAuth(request);
      await _sendJson(request.response, HttpStatus.ok, user.toJson());
      return;
    }

    if (action == 'users') {
      final currentUser = _requireAuth(request);
      _requireRoles(currentUser, {UserRole.admin});

      if (segments.length == 2 && method == 'GET') {
        final list =
            _store.users.values.map((u) => u.account.toJson()).toList();
        await _sendJson(request.response, HttpStatus.ok, list);
        return;
      }

      if (segments.length == 2 && method == 'POST') {
        final body = await _readJsonBody(request);
        final username =
            Validators.validateUsername('${body['username'] ?? ''}');
        final password =
            Validators.requireNonEmpty('${body['password'] ?? ''}', 'Password');
        if (password.length < 4) {
          throw ValidationException('Password must be at least 4 characters.');
        }
        if (_store.usernameExists(username)) {
          throw DuplicateRecordException(
            'Username "$username" already exists.',
          );
        }
        final role = UserRole.fromString('${body['role'] ?? ''}');
        final linkedId = Entity.readOptionalString(body, 'linkedPersonId');
        _validateLinkedPerson(role, linkedId);

        final account = UserAccount(
          id: _store.nextId('USR'),
          username: username,
          role: role,
          displayName: '${body['displayName'] ?? ''}',
          email: '${body['email'] ?? ''}',
          linkedPersonId: linkedId,
        );
        final salt = _store.generateSalt();
        _store.users[account.id] = StoredUser(
          account: account,
          salt: salt,
          passwordHash: _store.hashPassword(password, salt),
        );
        _store.save();
        await _sendJson(request.response, HttpStatus.created, account.toJson());
        return;
      }

      if (segments.length == 3) {
        final id = segments[2];
        final stored = _store.requireEntity(_store.users, id, 'User account');

        if (method == 'GET') {
          await _sendJson(
            request.response,
            HttpStatus.ok,
            stored.account.toJson(),
          );
          return;
        }

        if (method == 'PUT') {
          final body = await _readJsonBody(request);
          if (body.containsKey('username')) {
            final newUsername =
                Validators.validateUsername('${body['username'] ?? ''}');
            if (_store.usernameExists(newUsername, excludeId: id)) {
              throw DuplicateRecordException(
                'Username "$newUsername" is already in use.',
              );
            }
            stored.account.username = newUsername;
          }
          if (body.containsKey('displayName')) {
            stored.account.displayName = '${body['displayName'] ?? ''}';
          }
          if (body.containsKey('email')) {
            stored.account.email = '${body['email'] ?? ''}';
          }
          if (body.containsKey('role')) {
            final newRole = UserRole.fromString('${body['role'] ?? ''}');
            if (id == currentUser.id && newRole != UserRole.admin) {
              throw ValidationException(
                'You cannot demote your own currently active Admin account.',
              );
            }
            stored.account.role = newRole;
          }
          if (body.containsKey('linkedPersonId')) {
            final linkedId = Entity.readOptionalString(body, 'linkedPersonId');
            _validateLinkedPerson(stored.account.role, linkedId);
            stored.account.linkedPersonId = linkedId;
          }
          if (body.containsKey('password') &&
              body['password'] != null &&
              body['password'].toString().trim().isNotEmpty) {
            final newPassword = body['password'].toString().trim();
            if (newPassword.length < 4) {
              throw ValidationException(
                'Password must be at least 4 characters.',
              );
            }
            final salt = _store.generateSalt();
            stored.salt = salt;
            stored.passwordHash = _store.hashPassword(newPassword, salt);
          }
          _store.save();
          await _sendJson(
            request.response,
            HttpStatus.ok,
            stored.account.toJson(),
          );
          return;
        }

        if (method == 'DELETE') {
          if (id == currentUser.id) {
            throw ValidationException(
              'You cannot delete the currently logged-in Admin account.',
            );
          }
          _store.users.remove(id);
          _store.activeTokens.removeWhere((_, userId) => userId == id);
          _store.save();
          await _sendJson(request.response, HttpStatus.ok, {
            'deleted': true,
            'id': id,
          });
          return;
        }
      }
    }

    throw NotFoundException('Unknown auth route: $method ${request.uri.path}');
  }

  void _validateLinkedPerson(UserRole role, String? linkedId) {
    if (linkedId == null || linkedId.isEmpty) return;
    if (role == UserRole.student && !_store.students.containsKey(linkedId)) {
      throw NotFoundException('Linked student "$linkedId" does not exist.');
    }
    if (role == UserRole.teacher && !_store.teachers.containsKey(linkedId)) {
      throw NotFoundException('Linked teacher "$linkedId" does not exist.');
    }
  }

  // ---------------------------------------------------------------------------
  // Students (/students)
  // ---------------------------------------------------------------------------

  Future<void> _handleStudents(
    HttpRequest request,
    List<String> segments,
    String method,
    UserAccount user,
  ) async {
    if (segments.length == 1) {
      if (method == 'GET') {
        final query = (request.uri.queryParameters['q'] ?? '').trim().toLowerCase();
        Iterable<Student> items = _store.students.values;
        if (user.role == UserRole.student) {
          items = items.where((s) => s.id == user.linkedPersonId);
        }
        if (query.isNotEmpty) {
          items = items.where(
            (s) =>
                s.id.toLowerCase().contains(query) ||
                s.studentCode.toLowerCase().contains(query) ||
                s.name.toLowerCase().contains(query) ||
                s.major.toLowerCase().contains(query),
          );
        }
        await _sendJson(
          request.response,
          HttpStatus.ok,
          items.map((s) => s.toJson()).toList(),
        );
        return;
      }

      if (method == 'POST') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final code = Validators.validateCode(
          '${body['studentCode'] ?? ''}',
          'Student code',
        );
        final email = Validators.validateEmail('${body['email'] ?? ''}');
        if (_store.studentCodeExists(code)) {
          throw DuplicateRecordException(
            'A student with code "$code" already exists.',
          );
        }
        if (_store.studentEmailExists(email)) {
          throw DuplicateRecordException(
            'A student with email "$email" already exists.',
          );
        }
        final student = Student(
          id: _store.nextId('STU'),
          studentCode: code,
          name: '${body['name'] ?? ''}',
          email: email,
          phone: '${body['phone'] ?? ''}',
          major: '${body['major'] ?? ''}',
          yearLevel: Entity.readInt(body, 'yearLevel'),
          enrollmentDate: Entity.readOptionalString(body, 'enrollmentDate'),
        );
        _store.students[student.id] = student;
        _store.save();
        await _sendJson(request.response, HttpStatus.created, student.toJson());
        return;
      }
    }

    if (segments.length == 2) {
      final id = segments[1];
      if (user.role == UserRole.student && user.linkedPersonId != id) {
        throw AuthenticationException(
          'Students can only view their own profile.',
          statusCode: HttpStatus.forbidden,
        );
      }

      final existing = _store.requireEntity(_store.students, id, 'Student');

      if (method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, existing.toJson());
        return;
      }

      if (method == 'PUT') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final nextCode = body.containsKey('studentCode')
            ? Validators.validateCode(
                '${body['studentCode'] ?? ''}',
                'Student code',
              )
            : existing.studentCode;
        final nextEmail = body.containsKey('email')
            ? Validators.validateEmail('${body['email'] ?? ''}')
            : existing.email;

        if (_store.studentCodeExists(nextCode, excludeId: id)) {
          throw DuplicateRecordException(
            'Another student already uses code "$nextCode".',
          );
        }
        if (_store.studentEmailExists(nextEmail, excludeId: id)) {
          throw DuplicateRecordException(
            'Another student already uses email "$nextEmail".',
          );
        }

        final updated = Student(
          id: existing.id,
          studentCode: nextCode,
          name: body.containsKey('name') ? '${body['name'] ?? ''}' : existing.name,
          email: nextEmail,
          phone: body.containsKey('phone') ? '${body['phone'] ?? ''}' : existing.phone,
          major: body.containsKey('major') ? '${body['major'] ?? ''}' : existing.major,
          yearLevel: body.containsKey('yearLevel')
              ? Entity.readInt(body, 'yearLevel')
              : existing.yearLevel,
          enrollmentDate: body.containsKey('enrollmentDate')
              ? Entity.readOptionalString(body, 'enrollmentDate')
              : existing.enrollmentDate,
        );
        _store.students[id] = updated;
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, updated.toJson());
        return;
      }

      if (method == 'DELETE') {
        _requireRoles(user, {UserRole.admin});
        _store.students.remove(id);
        _store.enrollments.removeWhere((_, e) => e.studentId == id);
        _store.attendance.removeWhere((_, a) => a.studentId == id);
        _store.results.removeWhere((_, r) => r.studentId == id);
        for (final storedUser in _store.users.values) {
          if (storedUser.account.linkedPersonId == id) {
            storedUser.account.linkedPersonId = null;
          }
        }
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, {
          'deleted': true,
          'id': id,
        });
        return;
      }
    }

    throw ApiException(
      'Unsupported route: $method ${request.uri.path}',
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  // ---------------------------------------------------------------------------
  // Teachers (/teachers)
  // ---------------------------------------------------------------------------

  Future<void> _handleTeachers(
    HttpRequest request,
    List<String> segments,
    String method,
    UserAccount user,
  ) async {
    if (segments.length == 1) {
      if (method == 'GET') {
        await _sendJson(
          request.response,
          HttpStatus.ok,
          _store.teachers.values.map((t) => t.toJson()).toList(),
        );
        return;
      }

      if (method == 'POST') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final code = Validators.validateCode(
          '${body['employeeCode'] ?? ''}',
          'Employee code',
        );
        final email = Validators.validateEmail('${body['email'] ?? ''}');
        if (_store.teacherCodeExists(code)) {
          throw DuplicateRecordException(
            'A teacher with code "$code" already exists.',
          );
        }
        if (_store.teacherEmailExists(email)) {
          throw DuplicateRecordException(
            'A teacher with email "$email" already exists.',
          );
        }
        final teacher = Teacher(
          id: _store.nextId('TCH'),
          employeeCode: code,
          name: '${body['name'] ?? ''}',
          email: email,
          phone: '${body['phone'] ?? ''}',
          department: '${body['department'] ?? ''}',
          specialization: '${body['specialization'] ?? ''}',
        );
        _store.teachers[teacher.id] = teacher;
        _store.save();
        await _sendJson(request.response, HttpStatus.created, teacher.toJson());
        return;
      }
    }

    if (segments.length == 2) {
      final id = segments[1];
      final existing = _store.requireEntity(_store.teachers, id, 'Teacher');

      if (method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, existing.toJson());
        return;
      }

      if (method == 'PUT') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final nextCode = body.containsKey('employeeCode')
            ? Validators.validateCode(
                '${body['employeeCode'] ?? ''}',
                'Employee code',
              )
            : existing.employeeCode;
        final nextEmail = body.containsKey('email')
            ? Validators.validateEmail('${body['email'] ?? ''}')
            : existing.email;

        if (_store.teacherCodeExists(nextCode, excludeId: id)) {
          throw DuplicateRecordException(
            'Another teacher already uses code "$nextCode".',
          );
        }
        if (_store.teacherEmailExists(nextEmail, excludeId: id)) {
          throw DuplicateRecordException(
            'Another teacher already uses email "$nextEmail".',
          );
        }

        final updated = Teacher(
          id: existing.id,
          employeeCode: nextCode,
          name: body.containsKey('name') ? '${body['name'] ?? ''}' : existing.name,
          email: nextEmail,
          phone: body.containsKey('phone') ? '${body['phone'] ?? ''}' : existing.phone,
          department: body.containsKey('department')
              ? '${body['department'] ?? ''}'
              : existing.department,
          specialization: body.containsKey('specialization')
              ? '${body['specialization'] ?? ''}'
              : existing.specialization,
        );
        _store.teachers[id] = updated;
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, updated.toJson());
        return;
      }

      if (method == 'DELETE') {
        _requireRoles(user, {UserRole.admin});
        _store.teachers.remove(id);
        for (final course in _store.courses.values) {
          if (course.teacherId == id) {
            course.teacherId = null;
          }
        }
        for (final storedUser in _store.users.values) {
          if (storedUser.account.linkedPersonId == id) {
            storedUser.account.linkedPersonId = null;
          }
        }
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, {
          'deleted': true,
          'id': id,
        });
        return;
      }
    }

    throw ApiException(
      'Unsupported route: $method ${request.uri.path}',
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  // ---------------------------------------------------------------------------
  // Courses (/courses)
  // ---------------------------------------------------------------------------

  Future<void> _handleCourses(
    HttpRequest request,
    List<String> segments,
    String method,
    UserAccount user,
  ) async {
    if (segments.length == 1) {
      if (method == 'GET') {
        final teacherId = request.uri.queryParameters['teacherId']?.trim();
        Iterable<Course> items = _store.courses.values;
        if (teacherId != null && teacherId.isNotEmpty) {
          items = items.where((c) => c.teacherId == teacherId);
        }
        await _sendJson(
          request.response,
          HttpStatus.ok,
          items.map((c) => c.toJson()).toList(),
        );
        return;
      }

      if (method == 'POST') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final code = Validators.validateCode(
          '${body['code'] ?? ''}',
          'Course code',
        );
        if (_store.courseCodeExists(code)) {
          throw DuplicateRecordException(
            'A course with code "$code" already exists.',
          );
        }
        final teacherId = Entity.readOptionalString(body, 'teacherId');
        if (teacherId != null) {
          _store.requireEntity(_store.teachers, teacherId, 'Teacher');
        }
        final course = Course(
          id: _store.nextId('CRS'),
          code: code,
          title: '${body['title'] ?? ''}',
          description: Entity.readOptionalString(body, 'description') ?? '',
          credits: Entity.readInt(body, 'credits'),
          teacherId: teacherId,
        );
        _store.courses[course.id] = course;
        _store.save();
        await _sendJson(request.response, HttpStatus.created, course.toJson());
        return;
      }
    }

    if (segments.length == 2) {
      final id = segments[1];
      final existing = _store.requireEntity(_store.courses, id, 'Course');

      if (method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, existing.toJson());
        return;
      }

      if (method == 'PUT') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final nextCode = body.containsKey('code')
            ? Validators.validateCode('${body['code'] ?? ''}', 'Course code')
            : existing.code;

        if (_store.courseCodeExists(nextCode, excludeId: id)) {
          throw DuplicateRecordException(
            'Another course already uses code "$nextCode".',
          );
        }

        String? nextTeacherId = existing.teacherId;
        if (body.containsKey('teacherId')) {
          nextTeacherId = Entity.readOptionalString(body, 'teacherId');
          if (nextTeacherId != null) {
            _store.requireEntity(_store.teachers, nextTeacherId, 'Teacher');
          }
        }

        final updated = Course(
          id: existing.id,
          code: nextCode,
          title:
              body.containsKey('title') ? '${body['title'] ?? ''}' : existing.title,
          description: body.containsKey('description')
              ? (Entity.readOptionalString(body, 'description') ?? '')
              : existing.description,
          credits: body.containsKey('credits')
              ? Entity.readInt(body, 'credits')
              : existing.credits,
          teacherId: nextTeacherId,
        );
        _store.courses[id] = updated;
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, updated.toJson());
        return;
      }

      if (method == 'DELETE') {
        _requireRoles(user, {UserRole.admin});
        _store.courses.remove(id);
        _store.enrollments.removeWhere((_, e) => e.courseId == id);
        _store.attendance.removeWhere((_, a) => a.courseId == id);
        _store.results.removeWhere((_, r) => r.courseId == id);
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, {
          'deleted': true,
          'id': id,
        });
        return;
      }
    }

    throw ApiException(
      'Unsupported route: $method ${request.uri.path}',
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  // ---------------------------------------------------------------------------
  // Enrollments (/enrollments)
  // ---------------------------------------------------------------------------

  Future<void> _handleEnrollments(
    HttpRequest request,
    List<String> segments,
    String method,
    UserAccount user,
  ) async {
    if (segments.length == 1) {
      if (method == 'GET') {
        final studentId = request.uri.queryParameters['studentId']?.trim();
        final courseId = request.uri.queryParameters['courseId']?.trim();
        Iterable<Enrollment> items = _store.enrollments.values;

        if (user.role == UserRole.student) {
          items = items.where((e) => e.studentId == user.linkedPersonId);
        } else if (studentId != null && studentId.isNotEmpty) {
          items = items.where((e) => e.studentId == studentId);
        }

        if (courseId != null && courseId.isNotEmpty) {
          items = items.where((e) => e.courseId == courseId);
        }

        await _sendJson(
          request.response,
          HttpStatus.ok,
          items.map((e) => e.toJson()).toList(),
        );
        return;
      }

      if (method == 'POST') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final studentId =
            Validators.requireNonEmpty('${body['studentId'] ?? ''}', 'Student ID');
        final courseId =
            Validators.requireNonEmpty('${body['courseId'] ?? ''}', 'Course ID');

        _store.requireEntity(_store.students, studentId, 'Student');
        _store.requireEntity(_store.courses, courseId, 'Course');

        if (_store.isEnrolled(studentId, courseId)) {
          throw DuplicateRecordException(
            'Student "$studentId" is already enrolled in course "$courseId".',
          );
        }

        final enrollment = Enrollment(
          id: _store.nextId('ENR'),
          studentId: studentId,
          courseId: courseId,
          enrolledDate: Entity.readOptionalString(body, 'enrolledDate'),
          status: Entity.readOptionalString(body, 'status') ?? 'active',
        );
        _store.enrollments[enrollment.id] = enrollment;
        _store.save();
        await _sendJson(
          request.response,
          HttpStatus.created,
          enrollment.toJson(),
        );
        return;
      }
    }

    if (segments.length == 2) {
      final id = segments[1];
      final existing =
          _store.requireEntity(_store.enrollments, id, 'Enrollment');

      if (user.role == UserRole.student &&
          existing.studentId != user.linkedPersonId) {
        throw AuthenticationException(
          'Students can only view their own enrollments.',
          statusCode: HttpStatus.forbidden,
        );
      }

      if (method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, existing.toJson());
        return;
      }

      if (method == 'PUT') {
        _requireRoles(user, {UserRole.admin});
        final body = await _readJsonBody(request);
        final updated = Enrollment(
          id: existing.id,
          studentId: existing.studentId,
          courseId: existing.courseId,
          enrolledDate: body.containsKey('enrolledDate')
              ? Entity.readOptionalString(body, 'enrolledDate')
              : existing.enrolledDate,
          status: body.containsKey('status')
              ? '${body['status'] ?? ''}'
              : existing.status,
        );
        _store.enrollments[id] = updated;
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, updated.toJson());
        return;
      }

      if (method == 'DELETE') {
        _requireRoles(user, {UserRole.admin});
        _store.enrollments.remove(id);
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, {
          'deleted': true,
          'id': id,
        });
        return;
      }
    }

    throw ApiException(
      'Unsupported route: $method ${request.uri.path}',
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  // ---------------------------------------------------------------------------
  // Attendance (/attendance)
  // ---------------------------------------------------------------------------

  Future<void> _handleAttendance(
    HttpRequest request,
    List<String> segments,
    String method,
    UserAccount user,
  ) async {
    if (segments.length == 1) {
      if (method == 'GET') {
        final studentId = request.uri.queryParameters['studentId']?.trim();
        final courseId = request.uri.queryParameters['courseId']?.trim();
        final date = request.uri.queryParameters['date']?.trim();
        Iterable<AttendanceRecord> items = _store.attendance.values;

        if (user.role == UserRole.student) {
          items = items.where((a) => a.studentId == user.linkedPersonId);
        } else if (studentId != null && studentId.isNotEmpty) {
          items = items.where((a) => a.studentId == studentId);
        }
        if (courseId != null && courseId.isNotEmpty) {
          items = items.where((a) => a.courseId == courseId);
        }
        if (date != null && date.isNotEmpty) {
          items = items.where((a) => a.date == date);
        }

        await _sendJson(
          request.response,
          HttpStatus.ok,
          items.map((a) => a.toJson()).toList(),
        );
        return;
      }

      if (method == 'POST') {
        _requireRoles(user, {UserRole.admin, UserRole.teacher});
        final body = await _readJsonBody(request);
        final studentId =
            Validators.requireNonEmpty('${body['studentId'] ?? ''}', 'Student ID');
        final courseId =
            Validators.requireNonEmpty('${body['courseId'] ?? ''}', 'Course ID');
        final date = Validators.validateDate(
          '${body['date'] ?? ''}',
          fieldName: 'Attendance date',
        );

        _store.requireEntity(_store.students, studentId, 'Student');
        _store.requireEntity(_store.courses, courseId, 'Course');

        if (!_store.isEnrolled(studentId, courseId)) {
          throw ValidationException(
            'Cannot record attendance: student "$studentId" is not enrolled in course "$courseId".',
          );
        }
        if (_store.attendanceExists(studentId, courseId, date)) {
          throw DuplicateRecordException(
            'Attendance already recorded for student "$studentId" in course "$courseId" on $date. Update the existing record instead.',
          );
        }

        final record = AttendanceRecord(
          id: _store.nextId('ATT'),
          studentId: studentId,
          courseId: courseId,
          date: date,
          status: AttendanceStatus.fromString('${body['status'] ?? ''}'),
          remarks: Entity.readOptionalString(body, 'remarks') ?? '',
        );
        _store.attendance[record.id] = record;
        _store.save();
        await _sendJson(request.response, HttpStatus.created, record.toJson());
        return;
      }
    }

    if (segments.length == 2) {
      final id = segments[1];
      final existing =
          _store.requireEntity(_store.attendance, id, 'Attendance record');

      if (user.role == UserRole.student &&
          existing.studentId != user.linkedPersonId) {
        throw AuthenticationException(
          'Students can only view their own attendance.',
          statusCode: HttpStatus.forbidden,
        );
      }

      if (method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, existing.toJson());
        return;
      }

      if (method == 'PUT') {
        _requireRoles(user, {UserRole.admin, UserRole.teacher});
        final body = await _readJsonBody(request);
        final nextDate = body.containsKey('date')
            ? Validators.validateDate(
                '${body['date'] ?? ''}',
                fieldName: 'Attendance date',
              )
            : existing.date;

        if (_store.attendanceExists(
          existing.studentId,
          existing.courseId,
          nextDate,
          excludeId: id,
        )) {
          throw DuplicateRecordException(
            'Another attendance record already exists for that student, course, and date.',
          );
        }

        final updated = AttendanceRecord(
          id: existing.id,
          studentId: existing.studentId,
          courseId: existing.courseId,
          date: nextDate,
          status: body.containsKey('status')
              ? AttendanceStatus.fromString('${body['status'] ?? ''}')
              : existing.status,
          remarks: body.containsKey('remarks')
              ? (Entity.readOptionalString(body, 'remarks') ?? '')
              : existing.remarks,
        );
        _store.attendance[id] = updated;
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, updated.toJson());
        return;
      }

      if (method == 'DELETE') {
        _requireRoles(user, {UserRole.admin});
        _store.attendance.remove(id);
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, {
          'deleted': true,
          'id': id,
        });
        return;
      }
    }

    throw ApiException(
      'Unsupported route: $method ${request.uri.path}',
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  // ---------------------------------------------------------------------------
  // Academic Results (/results)
  // ---------------------------------------------------------------------------

  Future<void> _handleResults(
    HttpRequest request,
    List<String> segments,
    String method,
    UserAccount user,
  ) async {
    if (segments.length == 1) {
      if (method == 'GET') {
        final studentId = request.uri.queryParameters['studentId']?.trim();
        final courseId = request.uri.queryParameters['courseId']?.trim();
        Iterable<AcademicResult> items = _store.results.values;

        if (user.role == UserRole.student) {
          items = items.where((r) => r.studentId == user.linkedPersonId);
        } else if (studentId != null && studentId.isNotEmpty) {
          items = items.where((r) => r.studentId == studentId);
        }
        if (courseId != null && courseId.isNotEmpty) {
          items = items.where((r) => r.courseId == courseId);
        }

        await _sendJson(
          request.response,
          HttpStatus.ok,
          items.map((r) => r.toJson()).toList(),
        );
        return;
      }

      if (method == 'POST') {
        _requireRoles(user, {UserRole.admin, UserRole.teacher});
        final body = await _readJsonBody(request);
        final studentId =
            Validators.requireNonEmpty('${body['studentId'] ?? ''}', 'Student ID');
        final courseId =
            Validators.requireNonEmpty('${body['courseId'] ?? ''}', 'Course ID');

        _store.requireEntity(_store.students, studentId, 'Student');
        _store.requireEntity(_store.courses, courseId, 'Course');

        if (!_store.isEnrolled(studentId, courseId)) {
          throw ValidationException(
            'Cannot record academic result: student "$studentId" is not enrolled in course "$courseId".',
          );
        }
        if (_store.findResult(studentId, courseId) != null) {
          throw DuplicateRecordException(
            'An academic result already exists for student "$studentId" in course "$courseId". Use PUT to update scores.',
          );
        }

        final result = AcademicResult(
          id: _store.nextId('RES'),
          studentId: studentId,
          courseId: courseId,
          assignmentScore: Entity.readOptionalDouble(body, 'assignmentScore'),
          midtermScore: Entity.readOptionalDouble(body, 'midtermScore'),
          finalScore: Entity.readOptionalDouble(body, 'finalScore'),
        );
        _store.results[result.id] = result;
        _store.save();
        await _sendJson(request.response, HttpStatus.created, result.toJson());
        return;
      }
    }

    if (segments.length == 2) {
      final id = segments[1];
      final existing =
          _store.requireEntity(_store.results, id, 'Academic result');

      if (user.role == UserRole.student &&
          existing.studentId != user.linkedPersonId) {
        throw AuthenticationException(
          'Students can only view their own academic results.',
          statusCode: HttpStatus.forbidden,
        );
      }

      if (method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, existing.toJson());
        return;
      }

      if (method == 'PUT') {
        _requireRoles(user, {UserRole.admin, UserRole.teacher});
        final body = await _readJsonBody(request);
        final updated = AcademicResult(
          id: existing.id,
          studentId: existing.studentId,
          courseId: existing.courseId,
          assignmentScore: body.containsKey('assignmentScore')
              ? Entity.readOptionalDouble(body, 'assignmentScore')
              : existing.assignmentScore,
          midtermScore: body.containsKey('midtermScore')
              ? Entity.readOptionalDouble(body, 'midtermScore')
              : existing.midtermScore,
          finalScore: body.containsKey('finalScore')
              ? Entity.readOptionalDouble(body, 'finalScore')
              : existing.finalScore,
        );
        _store.results[id] = updated;
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, updated.toJson());
        return;
      }

      if (method == 'DELETE') {
        _requireRoles(user, {UserRole.admin});
        _store.results.remove(id);
        _store.save();
        await _sendJson(request.response, HttpStatus.ok, {
          'deleted': true,
          'id': id,
        });
        return;
      }
    }

    throw ApiException(
      'Unsupported route: $method ${request.uri.path}',
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String? _extractBearerToken(HttpRequest request) {
    final header = request.headers.value(HttpHeaders.authorizationHeader);
    if (header == null || !header.startsWith('Bearer ')) return null;
    final token = header.substring(7).trim();
    return token.isEmpty ? null : token;
  }

  UserAccount _requireAuth(HttpRequest request) {
    final token = _extractBearerToken(request);
    if (token == null) {
      throw AuthenticationException(
        'Missing authentication token. Please login first.',
        statusCode: HttpStatus.unauthorized,
      );
    }
    final user = _store.authenticateToken(token);
    if (user == null) {
      throw AuthenticationException(
        'Invalid or expired authentication token. Please login again.',
        statusCode: HttpStatus.unauthorized,
      );
    }
    return user;
  }

  void _requireRoles(UserAccount user, Set<UserRole> allowed) {
    if (!allowed.contains(user.role)) {
      throw AuthenticationException(
        'Access denied for role "${user.role.displayName}". '
        'Allowed roles: ${allowed.map((r) => r.displayName).join(', ')}.',
        statusCode: HttpStatus.forbidden,
      );
    }
  }

  Future<Map<String, dynamic>> _readJsonBody(HttpRequest request) async {
    final bodyText = await utf8.decoder.bind(request).join();
    if (bodyText.trim().isEmpty) {
      throw ValidationException('Request body cannot be empty.');
    }
    try {
      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        throw ValidationException('Request body must be a JSON object.');
      }
      return decoded;
    } on FormatException catch (e) {
      throw ValidationException('Invalid JSON request body: ${e.message}');
    }
  }

  Future<void> _sendJson(
    HttpResponse response,
    int statusCode,
    Object? payload,
  ) async {
    response.statusCode = statusCode;
    if (payload != null) {
      response.write(jsonEncode(payload));
    }
    await response.close();
  }
}
