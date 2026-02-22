import 'package:flutter/material.dart';
import '../database_helper.dart';
import '../models/polling_station.dart';

class EditStationScreen extends StatefulWidget {
  final PollingStation station;
  const EditStationScreen({super.key, required this.station});

  @override
  State<EditStationScreen> createState() => _EditStationScreenState();
}

class _EditStationScreenState extends State<EditStationScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _zoneController;
  late TextEditingController _provinceController;
  bool _isSaving = false;

  final List<String> _validPrefixes = [
    'โรงเรียน',
    'วัด',
    'เต็นท์',
    'ศาลา',
    'หอประชุม',
  ];

  @override
  void initState() {
    super.initState();
    // 3.1 Form populated with current data
    _nameController = TextEditingController(text: widget.station.stationName);
    _zoneController = TextEditingController(text: widget.station.zone);
    _provinceController = TextEditingController(text: widget.station.province);
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final newName = _nameController.text.trim();

    setState(() => _isSaving = true);

    // 3.2 Validation 1: New name must start with valid prefixes
    bool hasValidPrefix = false;
    for (String prefix in _validPrefixes) {
      if (newName.startsWith(prefix)) {
        hasValidPrefix = true;
        break;
      }
    }

    if (!hasValidPrefix) {
      // 3.4 Ensure error messages clearly distinguish
      _showErrorDialog(
        'รูปแบบชื่อผิด',
        'ชื่อสถานที่ต้องขึ้นต้นด้วยคำว่า: โรงเรียน, วัด, เต็นท์, ศาลา, หรือ หอประชุม เท่านั้น',
      );
      setState(() => _isSaving = false);
      return;
    }

    // 3.3 Validation 2: Check for duplicate names (excluding self)
    final isDuplicate = await DatabaseHelper.instance.checkStationNameExists(
      newName,
      widget.station.stationId,
    );
    if (isDuplicate) {
      // 3.4 Ensure error messages clearly distinguish
      _showErrorDialog(
        'ชื่อซ้ำ',
        'ชื่อหน่วยเลือกตั้ง "$newName" มีอยู่ในระบบแล้ว กรุณาใช้ชื่ออื่น',
      );
      setState(() => _isSaving = false);
      return;
    }

    // 3.5 Query incident count for this station before saving
    final incidentCount = await DatabaseHelper.instance
        .getIncidentCountForStation(widget.station.stationId);

    // 3.6 If count > 0, show confirmation Dialog warning user
    if (incidentCount > 0) {
      if (!mounted) return;
      final shouldProceed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('คำเตือน: มีการแจ้งเหตุแล้ว'),
          content: Text(
            'หน่วยนี้มีประวัติร้องเรียน $incidentCount เรื่อง ยืนยันการแก้ไขข้อมูลหรือไม่?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('ยกเลิก'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('ยืนยัน'),
            ),
          ],
        ),
      );

      if (shouldProceed != true) {
        setState(() => _isSaving = false);
        return;
      }
    }

    // 3.7 Perform SQL UPDATE on polling_station table
    final updatedStation = PollingStation(
      stationId: widget.station.stationId,
      stationName: newName,
      zone: _zoneController.text.trim(),
      province: _provinceController.text.trim(),
    );

    await DatabaseHelper.instance.updatePollingStation(updatedStation);

    if (!mounted) return;
    // Return true to signal successful update and trigger list refresh
    Navigator.pop(context, true);
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: const TextStyle(color: Colors.red)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ตกลง'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.home),
          onPressed: () =>
              Navigator.popUntil(context, (route) => route.isFirst),
        ),
        title: const Text('Edit Station details'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'ชื่อสถานที่ (Station Name)',
                  border: OutlineInputBorder(),
                  helperText:
                      'ต้องขึ้นต้นด้วย: โรงเรียน, วัด, เต็นท์, ศาลา, หรือ หอประชุม',
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'กรุณากรอกชื่อสถานที่'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _zoneController,
                decoration: const InputDecoration(
                  labelText: 'เขตเลือกตั้ง (Zone)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'กรุณากรอกเขตเลือกตั้ง'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _provinceController,
                decoration: const InputDecoration(
                  labelText: 'จังหวัด (Province)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    value == null || value.isEmpty ? 'กรุณากรอกจังหวัด' : null,
              ),
              const Spacer(),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _isSaving ? null : _handleSave,
                child: _isSaving
                    ? const CircularProgressIndicator()
                    : const Text(
                        'บันทึกการแก้ไข (Save Changes)',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _zoneController.dispose();
    _provinceController.dispose();
    super.dispose();
  }
}
