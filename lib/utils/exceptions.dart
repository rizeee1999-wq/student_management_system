/// Custom exception hierarchy for the Student Information Management System.
///
/// Using structured exceptions ensures all errors—validation, HTTP/API,
/// network, authentication, and JSON parsing—are caught gracefully without
/// crashing the console application.
class AppException implements Exception {
  final String _message;
  final String? _details;

  AppException(this._message, {String? details}) : _details = details;

  String get message => _message;
  String? get details => _details;

  @override
  String toString() =>
      _details == null || _details.isEmpty ? _message : '$_message ($_details)';
}

/// Thrown when user input or business rules fail validation.
class ValidationException extends AppException {
  ValidationException(super.message, {super.details});
}

/// Thrown when the REST API returns an error HTTP status code.
class ApiException extends AppException {
  final int _statusCode;

  ApiException(
    super.message, {
    required int statusCode,
    super.details,
  }) : _statusCode = statusCode;

  int get statusCode => _statusCode;

  @override
  String toString() => 'HTTP $_statusCode: ${super.toString()}';
}

/// Thrown when authentication fails (HTTP 401) or access is denied (HTTP 403).
class AuthenticationException extends ApiException {
  AuthenticationException(
    super.message, {
    super.statusCode = 401,
    super.details,
  });
}

/// Thrown when a requested resource does not exist (HTTP 404).
class NotFoundException extends ApiException {
  NotFoundException(
    super.message, {
    super.details,
  }) : super(statusCode: 404);
}

/// Thrown when attempting to create a duplicate record (HTTP 409).
class DuplicateRecordException extends ApiException {
  DuplicateRecordException(
    super.message, {
    super.details,
  }) : super(statusCode: 409);
}

/// Thrown when the REST API server cannot be reached or times out.
class NetworkException extends AppException {
  NetworkException(super.message, {super.details});
}

/// Thrown when an API JSON response cannot be decoded or mapped to a model.
class JsonParsingException extends AppException {
  JsonParsingException(super.message, {super.details});
}
