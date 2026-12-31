import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';

/// Represents an academic course offered by the institution.
class Course extends Entity {
  String _code;
  String _title;
  String _description;
  int _credits;
  String? _teacherId;

  Course({
    required super.id,
    required String code,
    required String title,
    required String description,
    required int credits,
    String? teacherId,
  })  : _code = Validators.validateCode(code, 'Course code'),
        _title = Validators.requireNonEmpty(title, 'Course title'),
        _description = description.trim(),
        _credits = Validators.validateCredits(credits),
        _teacherId =
            teacherId?.trim().isEmpty == true ? null : teacherId?.trim();

  String get code => _code;
  set code(String value) => _code = Validators.validateCode(value, 'Course code');

  String get title => _title;
  set title(String value) =>
      _title = Validators.requireNonEmpty(value, 'Course title');

  String get description => _description;
  set description(String value) => _description = value.trim();

  int get credits => _credits;
  set credits(int value) => _credits = Validators.validateCredits(value);

  String? get teacherId => _teacherId;
  set teacherId(String? value) =>
      _teacherId = value?.trim().isEmpty == true ? null : value?.trim();

  @override
  String get entityType => 'Course';

  @override
  String getSummary() =>
      '[$code] $title ($credits cr) - Teacher ID: ${teacherId ?? 'Unassigned'}';

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'title': title,
        'description': description,
        'credits': credits,
        'teacherId': teacherId,
      };

  factory Course.fromJson(Map<String, dynamic> json) {
    try {
      return Course(
        id: Entity.readRequiredString(json, 'id'),
        code: Entity.readRequiredString(json, 'code'),
        title: Entity.readRequiredString(json, 'title'),
        description: Entity.readOptionalString(json, 'description') ?? '',
        credits: Entity.readInt(json, 'credits'),
        teacherId: Entity.readOptionalString(json, 'teacherId'),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException('Failed to parse Course JSON.', details: '$e');
    }
  }
}
