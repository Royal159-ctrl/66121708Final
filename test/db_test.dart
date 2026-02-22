import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart';
import 'package:pre_exam/database_helper.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('Database is created and populated with sample data', () async {
    final dbHelper = DatabaseHelper.instance;

    final stations = await dbHelper.getAllPollingStations();
    expect(stations.length, 4);
    print('Polling Stations: \${stations.length}');

    final violations = await dbHelper.getAllViolationTypes();
    expect(violations.length, 5);
    print('Violation Types: \${violations.length}');

    final incidents = await dbHelper.getAllIncidentReports();
    expect(incidents.length, 3);
    print('Incident Reports: \${incidents.length}');
  });
}
