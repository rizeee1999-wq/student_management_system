import 'dart:io';

import 'package:student_management_system/api/api.dart';
import 'package:student_management_system/models/models.dart';
import 'package:student_management_system/screens/screens.dart';
import 'package:student_management_system/server/data_store.dart';
import 'package:student_management_system/server/rest_api_server.dart';
import 'package:student_management_system/utils/utils.dart';

/// Main entry point for the Student Information Management System console app.
///
/// Usage:
///   dart run bin/main.dart                          # Connects to http://127.0.0.1:8080
///   dart run bin/main.dart --api-url=http://...     # Connects to a custom REST API URL
///   dart run bin/main.dart --with-server            # Starts the built-in REST API server
///                                                   # automatically and connects via HTTP
Future<void> main(List<String> args) async {
  var apiUrl =
      Platform.environment['SIMS_API_URL']?.trim() ?? 'http://127.0.0.1:8080';
  var withServer = false;
  var embeddedPort = 8080;
  var dataPath = 'data/db.json';

  for (final arg in args) {
    if (arg == '--with-server') {
      withServer = true;
    } else if (arg.startsWith('--api-url=')) {
      apiUrl = arg.substring('--api-url='.length).trim();
    } else if (arg.startsWith('--port=')) {
      final parsed = int.tryParse(arg.substring('--port='.length).trim());
      if (parsed != null && parsed >= 0 && parsed <= 65535) {
        embeddedPort = parsed;
      }
    } else if (arg.startsWith('--data=')) {
      dataPath = arg.substring('--data='.length).trim();
    } else if (arg == '--help' || arg == '-h') {
      _printUsage();
      return;
    }
  }

  final io = ConsoleIO();
  RestApiServer? embeddedServer;

  if (withServer) {
    try {
      final store = DataStore(storagePath: dataPath);
      embeddedServer = RestApiServer(
        store: store,
        host: '127.0.0.1',
        port: embeddedPort,
      );
      await embeddedServer.start();
      apiUrl = embeddedServer.baseUrl;
      io.printSuccess('Built-in REST API server started at $apiUrl');
    } catch (e) {
      io.printError('Could not start built-in REST API server: $e');
      return;
    }
  }

  final session = AuthSession();
  final apiClient = ApiClient(
    config: ApiConfig(baseUrl: apiUrl),
    session: session,
  );

  final context = AppContext.create(io: io, apiClient: apiClient);

  try {
    final loginScreen = LoginScreen(context);
    await loginScreen.show();
  } catch (e) {
    io.printError('Fatal application error handled safely: $e');
  } finally {
    apiClient.close();
    await embeddedServer?.stop();
  }
}

void _printUsage() {
  stdout.writeln('Project 01: Student Information Management System (Dart CLI)');
  stdout.writeln('');
  stdout.writeln('Usage:');
  stdout.writeln('  dart run bin/main.dart [options]');
  stdout.writeln('');
  stdout.writeln('Options:');
  stdout.writeln(
    '  --api-url=<url>   REST API base URL (default: http://127.0.0.1:8080 or \$SIMS_API_URL)',
  );
  stdout.writeln(
    '  --with-server     Start the built-in REST API server automatically in this process',
  );
  stdout.writeln(
    '  --port=<port>     Port for --with-server (default: 8080, use 0 for random port)',
  );
  stdout.writeln(
    '  --data=<path>     JSON storage file path for --with-server (default: data/db.json)',
  );
  stdout.writeln('  -h, --help        Show this help message');
}
