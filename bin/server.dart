import 'dart:io';

import 'package:student_management_system/server/data_store.dart';
import 'package:student_management_system/server/rest_api_server.dart';

/// Standalone REST API server entry point.
///
/// Usage:
///   dart run bin/server.dart [--host=127.0.0.1] [--port=8080] [--data=data/db.json]
Future<void> main(List<String> args) async {
  var host = '127.0.0.1';
  var port = 8080;
  var dataPath = 'data/db.json';

  for (final arg in args) {
    if (arg.startsWith('--host=')) {
      host = arg.substring('--host='.length).trim();
    } else if (arg.startsWith('--port=')) {
      final parsed = int.tryParse(arg.substring('--port='.length).trim());
      if (parsed != null && parsed > 0 && parsed <= 65535) {
        port = parsed;
      }
    } else if (arg.startsWith('--data=')) {
      dataPath = arg.substring('--data='.length).trim();
    }
  }

  final store = DataStore(storagePath: dataPath);
  final server = RestApiServer(store: store, host: host, port: port);

  await server.start();
  stdout.writeln(
    'Student Information Management REST API running at ${server.baseUrl}',
  );
  stdout.writeln('Data file: $dataPath');
  stdout.writeln('Default accounts:');
  stdout.writeln('  Admin   : admin / admin123');
  stdout.writeln('  Teacher : teacher1 / teacher123');
  stdout.writeln('  Student : student1 / student123');
  stdout.writeln('Press Ctrl+C to stop.');

  ProcessSignal.sigint.watch().listen((_) async {
    stdout.writeln('\nShutting down REST API server...');
    await server.stop();
    exit(0);
  });
}
