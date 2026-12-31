import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';

/// Represents a student's academic scores and computed grade for a course.
///
/// Score weighting:
/// - Assignment: 20%
/// - Midterm Exam: 30%
/// - Final Exam: 50%
///
/// Grade scale:
/// - A: >= 90
/// - B: >= 80
/// - C: >= 70
/// - D: >= 60
/// - F: < 60
class AcademicResult extends Entity {
  static const double assignmentWeight = 0.20;
  static const double midtermWeight = 0.30;
  static const double finalWeight = 0.50;

  String _studentId;
  String _courseId;
  double? _assignmentScore;
  double? _midtermScore;
  double? _finalScore;

  AcademicResult({
    required super.id,
    required String studentId,
    required String courseId,
    double? assignmentScore,
    double? midtermScore,
    double? finalScore,
  })  : _studentId = Validators.requireNonEmpty(studentId, 'Student ID'),
        _courseId = Validators.requireNonEmpty(courseId, 'Course ID'),
        _assignmentScore = assignmentScore != null
            ? Validators.validateScore(
                assignmentScore,
                fieldName: 'Assignment score',
              )
            : null,
        _midtermScore = midtermScore != null
            ? Validators.validateScore(
                midtermScore,
                fieldName: 'Midterm score',
              )
            : null,
        _finalScore = finalScore != null
            ? Validators.validateScore(
                finalScore,
                fieldName: 'Final exam score',
              )
            : null;

  String get studentId => _studentId;
  set studentId(String value) =>
      _studentId = Validators.requireNonEmpty(value, 'Student ID');

  String get courseId => _courseId;
  set courseId(String value) =>
      _courseId = Validators.requireNonEmpty(value, 'Course ID');

  double? get assignmentScore => _assignmentScore;
  set assignmentScore(double? value) => _assignmentScore = value != null
      ? Validators.validateScore(value, fieldName: 'Assignment score')
      : null;

  double? get midtermScore => _midtermScore;
  set midtermScore(double? value) => _midtermScore = value != null
      ? Validators.validateScore(value, fieldName: 'Midterm score')
      : null;

  double? get finalScore => _finalScore;
  set finalScore(double? value) => _finalScore = value != null
      ? Validators.validateScore(value, fieldName: 'Final exam score')
      : null;

  /// Weighted total score on a 0-100 scale.
  double get totalScore {
    final total = (_assignmentScore ?? 0.0) * assignmentWeight +
        (_midtermScore ?? 0.0) * midtermWeight +
        (_finalScore ?? 0.0) * finalWeight;
    return double.parse(total.toStringAsFixed(2));
  }

  bool get isComplete =>
      _assignmentScore != null && _midtermScore != null && _finalScore != null;

  /// Letter grade (A, B, C, D, F) derived from [totalScore].
  String get grade => calculateGrade(totalScore);

  /// 4.0 GPA scale points corresponding to [grade].
  double get gradePoint => calculateGradePoint(grade);

  static String calculateGrade(double total) {
    if (total >= 90.0) return 'A';
    if (total >= 80.0) return 'B';
    if (total >= 70.0) return 'C';
    if (total >= 60.0) return 'D';
    return 'F';
  }

  static double calculateGradePoint(String letterGrade) {
    switch (letterGrade) {
      case 'A':
        return 4.0;
      case 'B':
        return 3.0;
      case 'C':
        return 2.0;
      case 'D':
        return 1.0;
      default:
        return 0.0;
    }
  }

  @override
  String get entityType => 'AcademicResult';

  @override
  String getSummary() {
    final a = _assignmentScore?.toStringAsFixed(1) ?? '-';
    final m = _midtermScore?.toStringAsFixed(1) ?? '-';
    final f = _finalScore?.toStringAsFixed(1) ?? '-';
    return 'Student $studentId | Course $courseId | '
        'A:$a M:$m F:$f => Total: ${totalScore.toStringAsFixed(2)} ($grade)';
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'studentId': studentId,
        'courseId': courseId,
        'assignmentScore': _assignmentScore,
        'midtermScore': _midtermScore,
        'finalScore': _finalScore,
        'totalScore': totalScore,
        'grade': grade,
      };

  factory AcademicResult.fromJson(Map<String, dynamic> json) {
    try {
      return AcademicResult(
        id: Entity.readRequiredString(json, 'id'),
        studentId: Entity.readRequiredString(json, 'studentId'),
        courseId: Entity.readRequiredString(json, 'courseId'),
        assignmentScore: Entity.readOptionalDouble(json, 'assignmentScore'),
        midtermScore: Entity.readOptionalDouble(json, 'midtermScore'),
        finalScore: Entity.readOptionalDouble(json, 'finalScore'),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException(
        'Failed to parse AcademicResult JSON.',
        details: '$e',
      );
    }
  }
}
