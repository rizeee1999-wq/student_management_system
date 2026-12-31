import 'package:student_management_system/models/models.dart';
import 'package:student_management_system/utils/exceptions.dart';
import 'package:test/test.dart';

void main() {
  group('OOP Hierarchy, Encapsulation & Polymorphism', () {
    test('Student, Teacher, and AdminUser inherit Person and Entity', () {
      final List<Person> people = [
        Student(
          id: 'STU-1',
          studentCode: 'STU001',
          name: 'Alice Johnson',
          email: 'alice@academy.edu',
          phone: '+1-555-0201',
          major: 'Computer Science',
          yearLevel: 2,
          enrollmentDate: '2025-09-01',
        ),
        Teacher(
          id: 'TCH-1',
          employeeCode: 'TCH001',
          name: 'Prof. Marcus Chen',
          email: 'm.chen@academy.edu',
          phone: '+1-555-0101',
          department: 'Computer Science',
          specialization: 'Algorithms',
        ),
        AdminUser(
          id: 'USR-1',
          adminCode: 'ADM001',
          name: 'Dr. Elena Vance',
          email: 'admin@academy.edu',
          phone: '+1-555-0001',
          department: 'Academic Office',
        ),
      ];

      expect(people, everyElement(isA<Entity>()));
      expect(people.map((p) => p.role).toList(), ['Student', 'Teacher', 'Admin']);

      // Polymorphic profile & summary overrides
      expect(people[0].getDisplayProfile()['Major'], 'Computer Science');
      expect(people[1].getDisplayProfile()['Department'], 'Computer Science');
      expect(people[2].getDisplayProfile()['Admin Code'], 'ADM001');
      expect(people[0].getSummary(), contains('STU001'));
      expect(people[1].getSummary(), contains('TCH001'));
      expect(people[2].getSummary(), contains('ADM001'));
    });

    test('Encapsulation setters enforce validation constraints', () {
      final student = Student(
        id: 'STU-1',
        studentCode: 'stu001',
        name: 'Alice',
        email: 'ALICE@ACADEMY.EDU',
        phone: '+1-555-0201',
        major: 'CS',
        yearLevel: 2,
      );
      expect(student.studentCode, 'STU001');
      expect(student.email, 'alice@academy.edu');

      expect(() => student.email = 'not-an-email', throwsA(isA<ValidationException>()));
      expect(() => student.yearLevel = 0, throwsA(isA<ValidationException>()));
      expect(() => student.yearLevel = 7, throwsA(isA<ValidationException>()));
      expect(() => student.name = '   ', throwsA(isA<ValidationException>()));
    });

    test('JSON round-trip serialization for domain models', () {
      final student = Student(
        id: 'STU-10',
        studentCode: 'STU010',
        name: 'Nora Lee',
        email: 'nora@academy.edu',
        phone: '555-1234',
        major: 'Mathematics',
        yearLevel: 3,
        enrollmentDate: '2024-09-01',
      );
      final parsedStudent = Student.fromJson(student.toJson());
      expect(parsedStudent.id, student.id);
      expect(parsedStudent.studentCode, student.studentCode);
      expect(parsedStudent.major, student.major);
      expect(parsedStudent.yearLevel, student.yearLevel);

      final course = Course(
        id: 'CRS-10',
        code: 'CS401',
        title: 'Compilers',
        description: 'Lexing, parsing, and codegen.',
        credits: 4,
        teacherId: 'TCH-1',
      );
      final parsedCourse = Course.fromJson(course.toJson());
      expect(parsedCourse.code, 'CS401');
      expect(parsedCourse.credits, 4);
      expect(parsedCourse.teacherId, 'TCH-1');

      final att = AttendanceRecord(
        id: 'ATT-10',
        studentId: 'STU-10',
        courseId: 'CRS-10',
        date: '2026-10-01',
        status: AttendanceStatus.late,
        remarks: 'Traffic delay',
      );
      final parsedAtt = AttendanceRecord.fromJson(att.toJson());
      expect(parsedAtt.status, AttendanceStatus.late);
      expect(parsedAtt.remarks, 'Traffic delay');
    });
  });

  group('AcademicResult Weighted Score & Grading', () {
    test('Calculates weighted total (20/30/50) and assigns A-F grades', () {
      final a = AcademicResult(
        id: 'RES-1',
        studentId: 'STU-1',
        courseId: 'CRS-1',
        assignmentScore: 95,
        midtermScore: 90,
        finalScore: 92,
      );
      // 95*0.2 + 90*0.3 + 92*0.5 = 19 + 27 + 46 = 92.0
      expect(a.totalScore, 92.0);
      expect(a.grade, 'A');
      expect(a.gradePoint, 4.0);
      expect(a.isComplete, isTrue);

      final b = AcademicResult(
        id: 'RES-2',
        studentId: 'STU-1',
        courseId: 'CRS-2',
        assignmentScore: 80,
        midtermScore: 85,
        finalScore: 82,
      );
      expect(b.totalScore, 82.5);
      expect(b.grade, 'B');

      final c = AcademicResult(
        id: 'RES-3',
        studentId: 'STU-1',
        courseId: 'CRS-3',
        assignmentScore: 70,
        midtermScore: 70,
        finalScore: 70,
      );
      expect(c.totalScore, 70.0);
      expect(c.grade, 'C');

      final d = AcademicResult(
        id: 'RES-4',
        studentId: 'STU-1',
        courseId: 'CRS-4',
        assignmentScore: 60,
        midtermScore: 60,
        finalScore: 60,
      );
      expect(d.totalScore, 60.0);
      expect(d.grade, 'D');

      final f = AcademicResult(
        id: 'RES-5',
        studentId: 'STU-1',
        courseId: 'CRS-5',
        assignmentScore: 50,
        midtermScore: 55,
        finalScore: 58,
      );
      expect(f.totalScore, 55.5);
      expect(f.grade, 'F');
      expect(f.gradePoint, 0.0);
    });

    test('Rejects out-of-range scores', () {
      expect(
        () => AcademicResult(
          id: 'RES-BAD',
          studentId: 'STU-1',
          courseId: 'CRS-1',
          assignmentScore: 105,
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => AcademicResult(
          id: 'RES-BAD2',
          studentId: 'STU-1',
          courseId: 'CRS-1',
          finalScore: -1,
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
