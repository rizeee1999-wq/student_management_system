import '../models/models.dart';
import 'menu_screen.dart';

/// Console screen for Functional Requirement 4: Attendance Management.
class AttendanceManagementScreen extends MenuScreen {
  AttendanceManagementScreen(super.context);

  @override
  String get screenTitle => 'Attendance Management';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Record Student Attendance',
        'Update Attendance Record',
        'Display Attendance by Course',
        'Calculate Student Attendance Percentage',
      ]);

      final choice = io.readMenuChoice(0, 4);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(_recordAttendance);
        case 2:
          await runGuarded(_updateAttendance);
        case 3:
          await runGuarded(_displayByCourse);
        case 4:
          await runGuarded(_calculatePercentage);
      }
      io.pause();
    }
  }

  Future<void> _recordAttendance() async {
    io.printSection('Record Student Attendance');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID');
    final enrolledStudents =
        await context.enrollmentService.getStudentsEnrolledInCourse(courseId);
    if (enrolledStudents.isEmpty) {
      io.printWarning('No students are currently enrolled in course $courseId.');
      return;
    }

    io.printSection('Students Enrolled in $courseId');
    renderStudentTable(enrolledStudents);

    final studentId = io.readRequiredString('Enter Student ID');
    final date = io.readDate('Session Date');
    final status = _readAttendanceStatus();
    final remarks = io.readOptionalString('Remarks');

    final created = await context.attendanceService.recordAttendance(
      studentId: studentId,
      courseId: courseId,
      date: date,
      status: status,
      remarks: remarks,
    );
    io.printSuccess('Attendance recorded (${created.id}): ${created.getSummary()}');
  }

  Future<void> _updateAttendance() async {
    io.printSection('Update Attendance Record');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID to view records');
    final records =
        await context.attendanceService.getAttendanceByCourse(courseId);
    final students = await context.studentService.getAllStudents();
    final studentMap = {for (final s in students) s.id: s};

    _renderAttendanceTable(records, studentMap);
    if (records.isEmpty) return;

    final id = io.readRequiredString('Enter Attendance ID to update (e.g. ATT-1)');
    final existing = await context.attendanceService.getAttendanceById(id);

    io.printInfo(
      'Current: Date=${existing.date}, Status=${existing.status.displayName}, '
      'Remarks="${existing.remarks}"',
    );
    final newStatus = _readAttendanceStatus(current: existing.status);
    final newDate = io.readDate('Session Date', defaultValue: existing.date);
    final newRemarks = io.readOptionalString(
      'Remarks',
      currentValue: existing.remarks,
    );

    final updated = await context.attendanceService.updateAttendance(
      id: existing.id,
      status: newStatus,
      date: newDate,
      remarks: newRemarks,
    );
    io.printSuccess('Attendance updated: ${updated.getSummary()}');
  }

  Future<void> _displayByCourse() async {
    io.printSection('Display Attendance by Course');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID');
    final course = await context.courseService.getCourseById(courseId);
    final records =
        await context.attendanceService.getAttendanceByCourse(course.id);
    final students = await context.studentService.getAllStudents();
    final studentMap = {for (final s in students) s.id: s};

    io.printSection('Attendance Records for ${course.code} - ${course.title}');
    _renderAttendanceTable(records, studentMap);
    io.printInfo('Total records: ${records.length}');
  }

  Future<void> _calculatePercentage() async {
    io.printSection('Calculate Student Attendance Percentage');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final studentId = io.readRequiredString('Enter Student ID');
    final student = await context.studentService.getStudentById(studentId);
    final enrolledCourses =
        await context.enrollmentService.getCoursesEnrolledByStudent(student.id);

    final statsList = <AttendanceStats>[];
    for (final course in enrolledCourses) {
      statsList.add(
        await context.attendanceService.calculateStudentAttendancePercentage(
          studentId: student.id,
          courseId: course.id,
        ),
      );
    }
    statsList.add(
      await context.attendanceService.calculateStudentAttendancePercentage(
        studentId: student.id,
      ),
    );

    io.printSection('Attendance Breakdown for ${student.name} (${student.studentCode})');
    io.writeln('Formula: Attendance % = ((Present + Late) / Total Sessions) * 100');
    renderAttendanceStatsTable(statsList);
  }

  AttendanceStatus _readAttendanceStatus({AttendanceStatus? current}) {
    io.writeln('Select Attendance Status:');
    io.writeln('  1. Present');
    io.writeln('  2. Late');
    io.writeln('  3. Absent');
    io.writeln('  4. Excused');
    if (current != null) {
      io.writeln('  (Current: ${current.displayName})');
    }
    final choice = io.readMenuChoice(1, 4, prompt: 'Status');
    switch (choice) {
      case 1:
        return AttendanceStatus.present;
      case 2:
        return AttendanceStatus.late;
      case 3:
        return AttendanceStatus.absent;
      default:
        return AttendanceStatus.excused;
    }
  }

  void _renderAttendanceTable(
    List<AttendanceRecord> records,
    Map<String, Student> studentMap,
  ) {
    io.printTable(
      ['Att ID', 'Date', 'Student ID', 'Student Name', 'Status', 'Remarks'],
      records.map((r) {
        final s = studentMap[r.studentId];
        return [
          r.id,
          r.date,
          r.studentId,
          s?.name ?? 'Unknown',
          r.status.displayName,
          r.remarks,
        ];
      }).toList(),
      emptyMessage: 'No attendance records found for this course.',
    );
  }
}
