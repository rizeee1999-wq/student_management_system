import '../models/models.dart';
import 'menu_screen.dart';

/// Console screen for Functional Requirement 5: Academic Results.
class AcademicResultScreen extends MenuScreen {
  AcademicResultScreen(super.context);

  @override
  String get screenTitle => 'Academic Results Management';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Record Assignment Score (20%)',
        'Record Midterm Examination Score (30%)',
        'Record Final Examination Score (50%)',
        'Record / Update All Scores Together',
        'View Results by Course (Totals & Grades)',
        'Display Student Academic Report',
      ]);

      final choice = io.readMenuChoice(0, 6);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(() => _recordSingleComponent('assignment'));
        case 2:
          await runGuarded(() => _recordSingleComponent('midterm'));
        case 3:
          await runGuarded(() => _recordSingleComponent('final'));
        case 4:
          await runGuarded(_recordAllScores);
        case 5:
          await runGuarded(_viewCourseResults);
        case 6:
          await runGuarded(_displayStudentReport);
      }
      io.pause();
    }
  }

  Future<(String, String)?> _pickEnrolledStudentAndCourse() async {
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return null;

    final courseId = io.readRequiredString('Enter Course ID');
    final students =
        await context.enrollmentService.getStudentsEnrolledInCourse(courseId);
    if (students.isEmpty) {
      io.printWarning('No students are enrolled in course $courseId.');
      return null;
    }

    io.printSection('Enrolled Students in $courseId');
    renderStudentTable(students);
    final studentId = io.readRequiredString('Enter Student ID');
    return (studentId, courseId);
  }

  Future<void> _recordSingleComponent(String component) async {
    final label = switch (component) {
      'assignment' => 'Assignment Score (0-100)',
      'midterm' => 'Midterm Examination Score (0-100)',
      _ => 'Final Examination Score (0-100)',
    };
    io.printSection('Record $label');

    final pair = await _pickEnrolledStudentAndCourse();
    if (pair == null) return;
    final (studentId, courseId) = pair;

    final score = io.readDouble(label, min: 0.0, max: 100.0);

    AcademicResult saved;
    switch (component) {
      case 'assignment':
        saved = await context.resultService.recordAssignmentScore(
          studentId: studentId,
          courseId: courseId,
          score: score,
        );
      case 'midterm':
        saved = await context.resultService.recordMidtermScore(
          studentId: studentId,
          courseId: courseId,
          score: score,
        );
      default:
        saved = await context.resultService.recordFinalScore(
          studentId: studentId,
          courseId: courseId,
          score: score,
        );
    }

    io.printSuccess('Score saved: ${saved.getSummary()}');
  }

  Future<void> _recordAllScores() async {
    io.printSection('Record / Update All Scores');
    final pair = await _pickEnrolledStudentAndCourse();
    if (pair == null) return;
    final (studentId, courseId) = pair;

    final assignment =
        io.readDouble('Assignment Score (0-100, weight 20%)', min: 0, max: 100);
    final midterm =
        io.readDouble('Midterm Exam Score (0-100, weight 30%)', min: 0, max: 100);
    final finalExam =
        io.readDouble('Final Exam Score (0-100, weight 50%)', min: 0, max: 100);

    final saved = await context.resultService.recordScores(
      studentId: studentId,
      courseId: courseId,
      assignmentScore: assignment,
      midtermScore: midterm,
      finalScore: finalExam,
    );
    io.printSuccess(
      'Academic result saved => Total: ${saved.totalScore.toStringAsFixed(2)}, '
      'Grade: ${saved.grade}',
    );
  }

  Future<void> _viewCourseResults() async {
    io.printSection('Academic Results by Course');
    final courses = await context.courseService.getAllCourses();
    renderCourseTable(courses);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID');
    final course = await context.courseService.getCourseById(courseId);
    final results =
        await context.resultService.getAllResults(courseId: course.id);
    final students = await context.studentService.getAllStudents();
    final studentMap = {for (final s in students) s.id: s};

    io.printSection('Results for ${course.code} - ${course.title}');
    io.printTable(
      ['Result ID', 'Student', 'Assign (20%)', 'Mid (30%)', 'Final (50%)', 'Total', 'Grade'],
      results.map((r) {
        final s = studentMap[r.studentId];
        return [
          r.id,
          s != null ? '${s.name} (${s.studentCode})' : r.studentId,
          r.assignmentScore?.toStringAsFixed(1) ?? '-',
          r.midtermScore?.toStringAsFixed(1) ?? '-',
          r.finalScore?.toStringAsFixed(1) ?? '-',
          r.totalScore.toStringAsFixed(2),
          r.grade,
        ];
      }).toList(),
      emptyMessage: 'No academic results recorded for this course.',
    );
  }

  Future<void> _displayStudentReport() async {
    io.printSection('Display Student Academic Report');
    final students = await context.studentService.getAllStudents();
    renderStudentTable(students);
    if (students.isEmpty) return;

    final studentId = io.readRequiredString('Enter Student ID');
    final report =
        await context.resultService.getStudentAcademicReport(studentId);
    renderAcademicReport(report);
  }
}
