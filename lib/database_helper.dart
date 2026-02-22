import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'models/polling_station.dart';
import 'models/violation_type.dart';
import 'models/incident_report.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('election_report.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY';
    const idTypeAuto = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT';
    const realType = 'REAL';
    const intType = 'INTEGER';

    // Create polling_station table
    await db.execute('''
CREATE TABLE polling_station (
  station_id $idType,
  station_name $textType,
  zone $textType,
  province $textType
)
''');

    // Create violation_type table
    await db.execute('''
CREATE TABLE violation_type (
  type_id $idType,
  type_name $textType,
  severity $textType
)
''');

    // Create incident_report table
    await db.execute('''
CREATE TABLE incident_report (
  report_id $idTypeAuto,
  station_id $intType,
  type_id $intType,
  reporter_name $textType,
  description $textType,
  evidence_photo $textType,
  timestamp $textType,
  ai_result $textType,
  ai_confidence $realType,
  FOREIGN KEY (station_id) REFERENCES polling_station (station_id),
  FOREIGN KEY (type_id) REFERENCES violation_type (type_id)
)
''');

    // Insert initial data for polling_station
    await db.rawInsert('''
      INSERT INTO polling_station (station_id, station_name, zone, province) VALUES
      (101, 'โรงเรียนวัดพระมหาธาตุ', 'เขต 1', 'นครศรีธรรมราช'),
      (102, 'เต็นท์หน้าตลาดท่าวัง', 'เขต 1', 'นครศรีธรรมราช'),
      (103, 'ศาลากลางหมู่บ้านคีรีวง', 'เขต 2', 'นครศรีธรรมราช'),
      (104, 'หอประชุมอำเภอทุ่งสง', 'เขต 3', 'นครศรีธรรมราช')
    ''');

    // Insert initial data for violation_type
    await db.rawInsert('''
      INSERT INTO violation_type (type_id, type_name, severity) VALUES
      (1, 'ซื้อสิทธิ์ขายเสียง (Buying Votes)', 'High'),
      (2, 'ขนคนไปลงคะแนน (Transportation)', 'High'),
      (3, 'หาเสียงเกินเวลา (Overtime Campaign)', 'Medium'),
      (4, 'ทำลายป้ายหาเสียง (Vandalism)', 'Low'),
      (5, 'เจ้าหน้าที่วางตัวไม่เป็นกลาง (Bias Official)', 'High')
    ''');

    // Insert initial data for incident_report
    await db.rawInsert('''
      INSERT INTO incident_report (report_id, station_id, type_id, reporter_name, description, evidence_photo, timestamp, ai_result, ai_confidence) VALUES
      (1, 101, 1, 'พลเมืองดี 01', 'พบเห็นการแจกเงินบริเวณหน้าหน่วย', NULL, '2026-02-08 09:30:00', 'Money', 0.95),
      (2, 102, 3, 'สมชาย ใจกล้า', 'มีการเปิดรถแห่เสียงดังรบกวน', NULL, '2026-02-08 10:15:00', 'Crowd', 0.75),
      (3, 103, 5, 'Anonymous', 'เจ้าหน้าที่พูดจาชี้นำผู้ลงคะแนน', NULL, '2026-02-08 11:00:00', NULL, 0.0)
    ''');
  }

  // --- CRUD Operations for PollingStation ---
  Future<List<PollingStation>> getAllPollingStations() async {
    final db = await instance.database;
    final result = await db.query('polling_station');
    return result.map((json) => PollingStation.fromMap(json)).toList();
  }

  // --- CRUD Operations for ViolationType ---
  Future<List<ViolationType>> getAllViolationTypes() async {
    final db = await instance.database;
    final result = await db.query('violation_type');
    return result.map((json) => ViolationType.fromMap(json)).toList();
  }

  // --- CRUD Operations for IncidentReport ---
  Future<IncidentReport> createIncidentReport(IncidentReport report) async {
    final db = await instance.database;
    final id = await db.insert('incident_report', report.toMap());
    return IncidentReport(
      reportId: id,
      stationId: report.stationId,
      typeId: report.typeId,
      reporterName: report.reporterName,
      description: report.description,
      evidencePhoto: report.evidencePhoto,
      timestamp: report.timestamp,
      aiResult: report.aiResult,
      aiConfidence: report.aiConfidence,
    );
  }

  Future<List<IncidentReport>> getAllIncidentReports() async {
    final db = await instance.database;
    final orderBy = 'timestamp DESC';
    final result = await db.query('incident_report', orderBy: orderBy);
    return result.map((json) => IncidentReport.fromMap(json)).toList();
  }

  // --- NEW: Phase 3 (Home Screen Requirements) ---
  
  // 1.6 Query total count of offline incidents
  Future<int> getIncidentCount() async {
    final db = await instance.database;
    final count = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM incident_report'));
    return count ?? 0;
  }

  // 1.7 Query Top 3 complained polling stations
  Future<List<Map<String, dynamic>>> getTopComplainedStations() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT ps.station_name, COUNT(ir.report_id) as complaint_count
      FROM polling_station ps
      LEFT JOIN incident_report ir ON ps.station_id = ir.station_id
      GROUP BY ps.station_id
      ORDER BY complaint_count DESC
      LIMIT 3
    ''');
  }

  // --- NEW: Phase 5 (Edit Polling Station Requirements) ---
  
  // 3.3 Validate Duplicate Names
  Future<bool> checkStationNameExists(String name, int excludeId) async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM polling_station WHERE station_name = ? AND station_id != ?',
      [name, excludeId]
    );
    final count = Sqflite.firstIntValue(result) ?? 0;
    return count > 0;
  }

  // 3.5 Query Incident count for single station
  Future<int> getIncidentCountForStation(int stationId) async {
    final db = await instance.database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM incident_report WHERE station_id = ?', [stationId])
    );
    return count ?? 0;
  }

  // 3.7 Update Polling Station
  Future<int> updatePollingStation(PollingStation station) async {
    final db = await instance.database;
    return await db.update(
      'polling_station',
      station.toMap(),
      where: 'station_id = ?',
      whereArgs: [station.stationId],
    );
  }

  // --- NEW: Phase 6 (Incident List Requirements) ---
  
  // 4.2 & 4.3 Get incidents with JOIN for friendly names
  Future<List<Map<String, dynamic>>> getIncidentsWithDetails() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT ir.*, ps.station_name, vt.type_name
      FROM incident_report ir
      JOIN polling_station ps ON ir.station_id = ps.station_id
      JOIN violation_type vt ON ir.type_id = vt.type_id
      ORDER BY ir.timestamp DESC
    ''');
  }

  // 4.7 Delete incident
  Future<int> deleteIncident(int id) async {
    final db = await instance.database;
    return await db.delete(
      'incident_report',
      where: 'report_id = ?',
      whereArgs: [id],
    );
  }

  // --- NEW: Phase 7 (Search & Filter Requirements) ---
  
  // 5.2 - 5.7 Combined Search & Filter
  Future<List<Map<String, dynamic>>> searchIncidents(String query, String severity) async {
    final db = await instance.database;
    
    // We start with a base JOIN query to get the full view
    String sql = '''
      SELECT ir.*, ps.station_name, vt.type_name, vt.severity
      FROM incident_report ir
      JOIN polling_station ps ON ir.station_id = ps.station_id
      JOIN violation_type vt ON ir.type_id = vt.type_id
      WHERE (ir.reporter_name LIKE ? OR ir.description LIKE ?)
    ''';
    
    List<dynamic> args = ['%$query%', '%$query%'];

    // 5.5 If severity is specified, append the JOIN condition
    if (severity != 'All') {
      sql += ' AND vt.severity = ?';
      args.add(severity);
    }
    
    sql += ' ORDER BY ir.timestamp DESC';
    
    return await db.rawQuery(sql, args);
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}
