import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pre_exam/database_helper.dart';

void main() async {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  print('Initializing database...');
  final dbHelper = DatabaseHelper.instance;

  final stations = await dbHelper.getAllPollingStations();
  print('Polling Stations: \${stations.length}');
  for (var s in stations) {
    print('- \${s.stationName} (\${s.province})');
  }

  final violations = await dbHelper.getAllViolationTypes();
  print('Violation Types: \${violations.length}');
  for (var v in violations) {
    print('- \${v.typeName} (\${v.severity})');
  }

  final incidents = await dbHelper.getAllIncidentReports();
  print('Incident Reports: \${incidents.length}');
  for (var i in incidents) {
    print('- \${i.reporterName}: \${i.description} [AI: \${i.aiResult} \${i.aiConfidence}]');
  }

  print('Success!');
  exit(0);
}
