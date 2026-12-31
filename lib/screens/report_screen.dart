import 'menu_screen.dart';

/// Console screen for Functional Requirement 6: Reports.
class ReportScreen extends MenuScreen {
  ReportScreen(super.context);

  @override
  String get screenTitle => 'Institutional Reports';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Total Students & Total Courses Summary',
        'Student Enrollment Reports',
        'Attendance Reports',
        'Student Grade Reports',
      ]);

      final choice = io.readMenuChoice(0, 4);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(_showTotalsReport);
        case 2:
          await runGuarded(_showEnrollmentReports);
        case 3:
          await runGuarded(_showAttendanceReports);
        case 4:
          await runGuarded(_showGradeReports);
      }
      io.pause();
    }
  }

  Future<void> _showTotalsReport() async {
    final totalStudents = await context.reportService.getTotalStudentsCount();
    final totalCourses = await context.reportService.getTotalCoursesCount();
    final teachers = await context.teacherService.getAllTeachers();
    final enrollments = await context.enrollmentService.getAllEnrollments();

    io.printKeyValueBox('Institutional Summary', {
      'Total Number of Students': totalStudents.toString(),
      'Total Number of Courses': totalCourses.toString(),
      'Total Number of Teachers': teachers.length.toString(),
      'Total Active Enrollments':
          enrollments.where((e) => e.status != 'dropped').length.toString(),
    });
  }

  Future<void> _showEnrollmentReports() async {
    io.printSection('Student Enrollment Reports');
    final summaries = await context.reportService.getEnrollmentReports();

    io.printTable(
      ['Course ID', 'Code', 'Course Title', 'Instructor', 'Enrolled', 'Students'],
      summaries.map((item) {
        final names = item.students.isEmpty
            ? '(None)'
            : item.students.map((s) => '${s.name} (${s.studentCode})').join(', ');
        return [
          item.course.id,
          item.course.code,
          item.course.title,
          item.teacher?.name ?? 'Unassigned',
          item.enrollmentCount.toString(),
          names,
        ];
      }).toList(),
      emptyMessage: 'No courses available for enrollment reporting.',
    );
  }

  Future<void> _showAttendanceReports() async {
    io.printSection('Attendance Reports');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);

    final courseId = io.readOptionalString(
      'Filter by Course ID (leave blank for all courses)',
    );
    final stats = await context.reportService.getAttendanceReports(
      courseId: courseId.isEmpty ? null : courseId,
    );

    renderAttendanceStatsTable(stats);
    final lowAttendance = stats
        .where((s) => s.totalSessions > 0 && s.attendancePercentage < 75.0)
        .toList();
    if (lowAttendance.isNotEmpty) {
      io.printWarning(
        'Students below 75% attendance: '
        '${lowAttendance.map((s) => '${s.studentName} (${s.attendancePercentage}%)').join(', ')}',
      );
    }
  }

  Future<void> _showGradeReports() async {
    io.printSection('Student Grade Reports');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);

    final courseId = io.readOptionalString(
      'Filter by Course ID (leave blank for all courses)',
    );
    final report = await context.reportService.getGradeReport(
      courseId: courseId.isEmpty ? null : courseId,
    );

    io.printTable(
      ['Student', 'Course', 'Assign', 'Midterm', 'Final', 'Total', 'Grade'],
      report.rows.map((row) {
        final r = row.result;
        return [
          '${row.student.name} (${row.student.studentCode})',
          '${row.course.code} - ${row.course.title}',
          r.assignmentScore?.toStringAsFixed(1) ?? '-',
          r.midtermScore?.toStringAsFixed(1) ?? '-',
          r.finalScore?.toStringAsFixed(1) ?? '-',
          r.totalScore.toStringAsFixed(2),
          r.grade,
        ];
      }).toList(),
      emptyMessage: 'No grade records available.',
    );

    if (report.rows.isNotEmpty) {
      io.printKeyValueBox('Grade Distribution Summary', {
        'Total Graded Entries': report.rows.length.toString(),
        'Overall Average Score': report.overallAverage.toStringAsFixed(2),
        'Grade A (>= 90)': '${report.gradeDistribution['A'] ?? 0}',
        'Grade B (80-89)': '${report.gradeDistribution['B'] ?? 0}',
        'Grade C (70-79)': '${report.gradeDistribution['C'] ?? 0}',
        'Grade D (60-69)': '${report.gradeDistribution['D'] ?? 0}',
        'Grade F (< 60)': '${report.gradeDistribution['F'] ?? 0}',
      });
    }
  }
}
