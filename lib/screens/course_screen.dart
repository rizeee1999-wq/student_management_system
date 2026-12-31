import '../utils/validators.dart';
import 'menu_screen.dart';

/// Console screen for Functional Requirement 2: Course Management.
class CourseManagementScreen extends MenuScreen {
  CourseManagementScreen(super.context);

  @override
  String get screenTitle => 'Course Management';

  @override
  Future<void> show() async {
    while (true) {
      io.printMenu(screenTitle, const [
        'Create New Course',
        'Display All Courses',
        'Update Course Information',
        'Delete Course',
        'Assign Teacher to Course',
      ]);

      final choice = io.readMenuChoice(0, 5);
      if (choice == 0) return;

      switch (choice) {
        case 1:
          await runGuarded(_createCourse);
        case 2:
          await runGuarded(_displayAllCourses);
        case 3:
          await runGuarded(_updateCourse);
        case 4:
          await runGuarded(_deleteCourse);
        case 5:
          await runGuarded(_assignTeacher);
      }
      io.pause();
    }
  }

  Future<void> _createCourse() async {
    io.printSection('Create New Course');
    final code = io.readRequiredString(
      'Course Code (e.g. CS305)',
      validator: (v) => Validators.validateCode(v, 'Course code'),
    );
    final title = io.readRequiredString('Course Title');
    final description = io.readOptionalString('Description');
    final credits = io.readInt('Credits (1-6)', min: 1, max: 6);

    final teachers = await context.teacherService.getAllTeachers();
    String? teacherId;
    if (teachers.isNotEmpty) {
      io.printSection('Available Teachers');
      renderTeacherTable(teachers);
      final chosen = io.readOptionalString(
        'Teacher ID to assign (leave blank for Unassigned)',
      );
      teacherId = chosen.isEmpty ? null : chosen;
    }

    final created = await context.courseService.createCourse(
      code: code,
      title: title,
      description: description,
      credits: credits,
      teacherId: teacherId,
    );
    io.printSuccess('Course created: ${created.getSummary()} (ID: ${created.id})');
  }

  Future<void> _displayAllCourses() async {
    io.printSection('All Courses');
    final courses = await context.courseService.getAllCourses();
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};
    renderCourseTable(courses, teachers: teacherMap);
    io.printInfo('Total courses: ${courses.length}');
  }

  Future<void> _updateCourse() async {
    io.printSection('Update Course Information');
    final courses = await context.courseService.getAllCourses();
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};
    renderCourseTable(courses, teachers: teacherMap);
    if (courses.isEmpty) return;

    final id = io.readRequiredString('Enter Course ID to update (e.g. CRS-1)');
    final existing = await context.courseService.getCourseById(id);

    io.printInfo('Press Enter to keep the current value.');
    final code = io.readOptionalString(
      'Course Code',
      currentValue: existing.code,
      validator: (v) => Validators.validateCode(v, 'Course code'),
    );
    final title =
        io.readOptionalString('Course Title', currentValue: existing.title);
    final description = io.readOptionalString(
      'Description',
      currentValue: existing.description,
    );
    final credits = io.readInt(
      'Credits (1-6)',
      min: 1,
      max: 6,
      defaultValue: existing.credits,
    );

    final updated = await context.courseService.updateCourse(
      id: existing.id,
      code: code,
      title: title,
      description: description,
      credits: credits,
      teacherId: existing.teacherId,
    );
    io.printSuccess('Course updated: ${updated.getSummary()}');
  }

  Future<void> _deleteCourse() async {
    io.printSection('Delete Course');
    final courses = await context.courseService.getAllCourses();
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};
    renderCourseTable(courses, teachers: teacherMap);
    if (courses.isEmpty) return;

    final id = io.readRequiredString('Enter Course ID to delete');
    final target = await context.courseService.getCourseById(id);

    io.printWarning(
      'Deleting "${target.code} - ${target.title}" will also remove all '
      'enrollments, attendance, and results for this course.',
    );
    if (!io.confirm('Are you sure you want to delete this course?')) {
      io.printInfo('Delete cancelled.');
      return;
    }

    await context.courseService.deleteCourse(target.id);
    io.printSuccess('Course "${target.code} - ${target.title}" deleted.');
  }

  Future<void> _assignTeacher() async {
    io.printSection('Assign Teacher to Course');
    final courses = await context.courseService.getAllCourses();
    final teachers = await context.teacherService.getAllTeachers();
    final teacherMap = {for (final t in teachers) t.id: t};

    renderCourseTable(courses, teachers: teacherMap);
    if (courses.isEmpty) return;

    final courseId = io.readRequiredString('Enter Course ID');
    await context.courseService.getCourseById(courseId);

    io.printSection('Available Teachers');
    renderTeacherTable(teachers);
    final teacherInput = io.readOptionalString(
      'Enter Teacher ID (or leave blank to unassign)',
    );

    final updated = await context.courseService.assignTeacher(
      courseId: courseId,
      teacherId: teacherInput.isEmpty ? null : teacherInput,
    );
    final assignedName = updated.teacherId == null
        ? 'Unassigned'
        : (teacherMap[updated.teacherId]?.name ?? updated.teacherId!);
    io.printSuccess(
      'Updated instructor for ${updated.code} (${updated.title}) -> $assignedName.',
    );
  }
}
