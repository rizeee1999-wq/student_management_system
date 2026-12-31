/// Configuration for connecting to the Student Information Management REST API.
class ApiConfig {
  final String _baseUrl;
  final Duration _timeout;

  ApiConfig({
    String baseUrl = 'http://127.0.0.1:8080',
    Duration timeout = const Duration(seconds: 10),
  })  : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _timeout = timeout;

  String get baseUrl => _baseUrl;
  Duration get timeout => _timeout;
}
