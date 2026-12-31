import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/auth_session.dart';
import '../utils/exceptions.dart';
import 'api_config.dart';

/// HTTP client wrapper over `package:http` that handles:
/// - Bearer authentication token attachment via [AuthSession]
/// - GET, POST, PUT, DELETE requests
/// - JSON encoding/decoding of objects and arrays
/// - HTTP status code mapping into structured [AppException] subclasses
class ApiClient {
  final ApiConfig _config;
  final AuthSession _session;
  final http.Client _httpClient;

  ApiClient({
    required ApiConfig config,
    required AuthSession session,
    http.Client? httpClient,
  })  : _config = config,
        _session = session,
        _httpClient = httpClient ?? http.Client();

  ApiConfig get config => _config;
  AuthSession get session => _session;

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('${_config.baseUrl}$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return base;
    }
    final filtered = <String, String>{};
    for (final entry in queryParameters.entries) {
      if (entry.value.trim().isNotEmpty) {
        filtered[entry.key] = entry.value.trim();
      }
    }
    return filtered.isEmpty ? base : base.replace(queryParameters: filtered);
  }

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    final token = _session.token;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final uri = _buildUri(path, queryParameters);
    return _execute(() => _httpClient.get(uri, headers: _buildHeaders()));
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = _buildUri(path);
    final payload = body != null ? jsonEncode(body) : null;
    return _execute(
      () => _httpClient.post(uri, headers: _buildHeaders(), body: payload),
    );
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = _buildUri(path);
    final payload = body != null ? jsonEncode(body) : null;
    return _execute(
      () => _httpClient.put(uri, headers: _buildHeaders(), body: payload),
    );
  }

  Future<dynamic> delete(String path) async {
    final uri = _buildUri(path);
    return _execute(() => _httpClient.delete(uri, headers: _buildHeaders()));
  }

  Future<Map<String, dynamic>> getObject(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final data = await get(path, queryParameters: queryParameters);
    return _expectMap(data, path);
  }

  Future<List<Map<String, dynamic>>> getList(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final data = await get(path, queryParameters: queryParameters);
    return _expectListOfMaps(data, path);
  }

  Future<Map<String, dynamic>> postObject(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final data = await post(path, body: body);
    return _expectMap(data, path);
  }

  Future<Map<String, dynamic>> putObject(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final data = await put(path, body: body);
    return _expectMap(data, path);
  }

  Future<dynamic> _execute(Future<http.Response> Function() request) async {
    http.Response response;
    try {
      response = await request().timeout(_config.timeout);
    } on TimeoutException {
      throw NetworkException(
        'Request to ${_config.baseUrl} timed out after '
        '${_config.timeout.inSeconds}s.',
      );
    } on SocketException catch (e) {
      throw NetworkException(
        'Unable to connect to the API server at ${_config.baseUrl}. '
        'Please verify the server is running.',
        details: e.message,
      );
    } on http.ClientException catch (e) {
      throw NetworkException(
        'HTTP connection error while contacting ${_config.baseUrl}.',
        details: e.message,
      );
    }

    return _handleResponse(response);
  }

  dynamic _handleResponse(http.Response response) {
    final status = response.statusCode;
    final bodyText = response.body.trim();

    dynamic decoded;
    if (bodyText.isNotEmpty) {
      try {
        decoded = jsonDecode(bodyText);
      } on FormatException catch (e) {
        if (status >= 200 && status < 300) {
          throw JsonParsingException(
            'API returned malformed JSON (HTTP $status).',
            details: e.message,
          );
        }
        decoded = {'error': bodyText};
      }
    }

    if (status >= 200 && status < 300) {
      return decoded;
    }

    final errorMessage = _extractErrorMessage(decoded, status);

    if (status == 401 || status == 403) {
      throw AuthenticationException(errorMessage, statusCode: status);
    }
    if (status == 404) {
      throw NotFoundException(errorMessage);
    }
    if (status == 409) {
      throw DuplicateRecordException(errorMessage);
    }
    if (status == 400 || status == 422) {
      throw ValidationException(errorMessage);
    }

    throw ApiException(errorMessage, statusCode: status);
  }

  String _extractErrorMessage(dynamic decoded, int statusCode) {
    if (decoded is Map<String, dynamic>) {
      final msg = decoded['error'] ?? decoded['message'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString().trim();
      }
    }
    return 'API request failed with status code $statusCode.';
  }

  Map<String, dynamic> _expectMap(dynamic data, String path) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw JsonParsingException(
      'Expected a JSON object from "$path", got ${data.runtimeType}.',
    );
  }

  List<Map<String, dynamic>> _expectListOfMaps(dynamic data, String path) {
    List<dynamic>? rawList;
    if (data is List<dynamic>) {
      rawList = data;
    } else if (data is Map<String, dynamic> && data['data'] is List<dynamic>) {
      rawList = data['data'] as List<dynamic>;
    }

    if (rawList == null) {
      throw JsonParsingException(
        'Expected a JSON array from "$path", got ${data.runtimeType}.',
      );
    }

    final result = <Map<String, dynamic>>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) {
        throw JsonParsingException(
          'Expected JSON objects inside array from "$path".',
        );
      }
      result.add(item);
    }
    return result;
  }

  void close() {
    _httpClient.close();
  }
}
