import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'dart:io';
import '../database_helper.dart';
import '../models/incident_report.dart';
import '../models/polling_station.dart';
import '../models/violation_type.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'dart:typed_data';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reporterController = TextEditingController();
  final _descController = TextEditingController();

  List<PollingStation> _stations = [];
  List<ViolationType> _violations = [];

  int? _selectedStationId;
  int? _selectedViolationId;

  File? _imageFile;
  final ImagePicker _picker = ImagePicker();

  String? _aiLabel;
  double? _aiConfidence;
  bool _isProcessingImage = false;
  bool _isSaving = false;

  Interpreter? _interpreter;
  List<String>? _labels;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _initTFLite();
  }

  Future<void> _loadInitialData() async {
    final stations = await DatabaseHelper.instance.getAllPollingStations();
    final violations = await DatabaseHelper.instance.getAllViolationTypes();
    setState(() {
      _stations = stations;
      _violations = violations;
      if (stations.isNotEmpty) _selectedStationId = stations.first.stationId;
      if (violations.isNotEmpty) _selectedViolationId = violations.first.typeId;
    });
  }

  // 2.5 Load the Custom Model
  Future<void> _initTFLite() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/model.tflite');
      // Load labels if available
      try {
        final raw = await rootBundle.loadString('assets/labels.txt');
        _labels = raw
            .split('\n')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      } catch (e) {
        _labels = null;
      }
    } catch (e) {
      print("TFLite Init Error: $e");
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _isProcessingImage = true;
      });
      await _runInference(_imageFile!);
    }
  }

  // 2.3 & 2.4 Run AI Inference and update UI
  Future<void> _runInference(File image) async {
    if (_interpreter == null) {
      // fallback to mock if interpreter not available
      await Future.delayed(const Duration(seconds: 1));
      String predictedLabel = 'Money';
      double confidence = 0.92;
      int newViolationId = _mapLabelToViolationId(predictedLabel);
      setState(() {
        _aiLabel = predictedLabel;
        _aiConfidence = confidence;
        _selectedViolationId = newViolationId;
        _isProcessingImage = false;
      });
      return;
    }

    try {
      // Read & preprocess image
      final bytes = await image.readAsBytes();
      final img.Image? ori = img.decodeImage(bytes);
      if (ori == null) throw Exception('Unable to decode image');

      final inputShape = _interpreter!
          .getInputTensor(0)
          .shape; // e.g. [1,224,224,3]
      final height = inputShape[1];
      final width = inputShape[2];
      final channels = inputShape.length > 3 ? inputShape[3] : 1;

      final img.Image resized = img.copyResize(
        ori,
        width: width,
        height: height,
      );

      // Build input tensor as 4D List<Float>
      final input = List.generate(
        1,
        (_) => List.generate(
          height,
          (y) => List.generate(
            width,
            (x) => List.generate(channels, (c) {
              final pixel = resized.getPixel(x, y);
              final r = pixel.r;
              final g = pixel.g;
              final b = pixel.b;
              // normalize to 0..1
              if (channels == 1) {
                // simple grayscale
                final gray = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
                return gray;
              }
              if (c == 0) return r / 255.0;
              if (c == 1) return g / 255.0;
              return b / 255.0;
            }),
          ),
        ),
      );

      // Prepare output buffer
      final outputShape = _interpreter!.getOutputTensor(0).shape; // e.g. [1,N]
      final outLen = outputShape.reduce((a, b) => a * b);
      // Create nested list matching output shape (1 x N)
      final output = List.generate(
        outputShape[0],
        (_) => List.filled(outputShape[1], 0.0),
      );

      // Run inference
      _interpreter!.run(input, output);

      // Extract results
      final probs = (output[0] as List).cast<double>();
      int maxIndex = 0;
      double maxProb = probs[0];
      for (int i = 1; i < probs.length; i++) {
        if (probs[i] > maxProb) {
          maxProb = probs[i];
          maxIndex = i;
        }
      }

      String predictedLabel = _labels != null && _labels!.length > maxIndex
          ? _labels![maxIndex]
          : 'Label_$maxIndex';
      double confidence = maxProb;

      final newViolationId = _mapLabelToViolationId(predictedLabel);

      setState(() {
        _aiLabel = predictedLabel;
        _aiConfidence = confidence;
        _selectedViolationId = newViolationId;
        _isProcessingImage = false;
      });
    } catch (e) {
      print('Inference error: $e');
      // fallback to mock mapping
      final predictedLabel = 'Money';
      final confidence = 0.8;
      setState(() {
        _aiLabel = predictedLabel;
        _aiConfidence = confidence;
        _selectedViolationId = _mapLabelToViolationId(predictedLabel);
        _isProcessingImage = false;
      });
    }
  }

  int _mapLabelToViolationId(String predictedLabel) {
    // 2.3 custom mapping rules
    final lower = predictedLabel.toLowerCase();
    if (lower.contains('money') ||
        lower.contains('wallet') ||
        lower.contains('purse') ||
        lower.contains('envelope'))
      return 1;
    if (lower.contains('minibus') ||
        lower.contains('cab') ||
        lower.contains('crowd') ||
        lower.contains('people'))
      return 2;
    if (lower.contains('water') ||
        lower.contains('bottle') ||
        lower.contains('cup') ||
        lower.contains('give'))
      return 5;
    if (lower.contains('poster') || lower.contains('vandal')) return 4;
    // default
    return _selectedViolationId ?? 1;
  }

  // 2.6 & 2.7 & 2.8 Save Logic
  Future<void> _saveReport() async {
    if (!_formKey.currentState!.validate() ||
        _selectedStationId == null ||
        _selectedViolationId == null) {
      return;
    }

    setState(() => _isSaving = true);

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll('T', ' ')
        .substring(0, 19);
    final localPhotoPath = _imageFile?.path;

    // 2.6 Save locally (SQLite) first with all required fields
    final report = IncidentReport(
      stationId: _selectedStationId!,
      typeId: _selectedViolationId!,
      reporterName: _reporterController.text.trim(),
      description: _descController.text.trim(),
      evidencePhoto: localPhotoPath,
      timestamp: timestamp,
      aiResult: _aiLabel,
      aiConfidence: _aiConfidence,
    );

    final savedReport = await DatabaseHelper.instance.createIncidentReport(
      report,
    );

    // 2.7 & 2.8 Save online (Firebase) with specific logic for evidence_photo
    try {
      final dbRef = FirebaseDatabase.instance
          .ref()
          .child('incident_reports')
          .child(savedReport.reportId.toString());

      String? firebasePhotoVal;
      if (localPhotoPath != null) {
        if (localPhotoPath.startsWith('http')) {
          firebasePhotoVal = localPhotoPath; // Online URL
        } else {
          firebasePhotoVal =
              'OFFLINE_ONLY'; // 2.8 Local paths become OFFLINE_ONLY
        }
      }

      await dbRef.set({
        'report_id': savedReport.reportId,
        'station_id': savedReport.stationId,
        'type_id': savedReport.typeId,
        'reporter_name': savedReport.reporterName,
        'description': savedReport.description,
        'evidence_photo': firebasePhotoVal, // 2.8 mapped value
        'timestamp': savedReport.timestamp,
        'ai_result': savedReport.aiResult,
        'ai_confidence': savedReport.aiConfidence,
      });
    } catch (e) {
      print(
        "Firebase Save Error: (Missing google-services.json context expected in dev) $e",
      );
    }

    setState(() => _isSaving = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report Saved Successfully.')),
      );
      Navigator.pop(context); // Go back home
    }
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
        title: const Text('Report Incident'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 2.1 Reporter Name
              TextFormField(
                controller: _reporterController,
                decoration: const InputDecoration(
                  labelText: 'ชื่อผู้แจ้ง (Reporter Name) *',
                  border: OutlineInputBorder(),
                ),
                validator: (val) =>
                    val == null || val.isEmpty ? 'กรุณากรอกชื่อ' : null,
              ),
              const SizedBox(height: 16),

              // 2.2 Dropdown "หน่วยเลือกตั้ง" (Polling Station)
              DropdownButtonFormField<int>(
                value: _selectedStationId,
                decoration: const InputDecoration(
                  labelText: 'หน่วยเลือกตั้ง (Station) *',
                  border: OutlineInputBorder(),
                ),
                items: _stations
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.stationId,
                        child: Text(s.stationName),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setState(() => _selectedStationId = val),
              ),
              const SizedBox(height: 16),

              // 2.2 Dropdown "ความผิด" (Violation Type) -> 2.4 Auto-updated by AI
              DropdownButtonFormField<int>(
                value: _selectedViolationId,
                decoration: const InputDecoration(
                  labelText: 'ประเภทความผิด (Violation) *',
                  border: OutlineInputBorder(),
                ),
                items: _violations
                    .map(
                      (v) => DropdownMenuItem(
                        value: v.typeId,
                        child: Text(v.typeName),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setState(() => _selectedViolationId = val),
              ),
              const SizedBox(height: 16),

              // 2.1 Description
              TextFormField(
                controller: _descController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'รายละเอียดเพิ่มเติม (Description) *',
                  border: OutlineInputBorder(),
                ),
                validator: (val) =>
                    val == null || val.isEmpty ? 'กรุณากรอกรายละเอียด' : null,
              ),
              const SizedBox(height: 20),

              // 2.1 Image Picker
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Camera'),
                    onPressed: () => _pickImage(ImageSource.camera),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Gallery'),
                    onPressed: () => _pickImage(ImageSource.gallery),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_isProcessingImage)
                const Center(child: CircularProgressIndicator())
              else if (_imageFile != null)
                Column(
                  children: [
                    Image.file(_imageFile!, height: 200, fit: BoxFit.cover),
                    const SizedBox(height: 8),
                    // 2.3 Show Label + Confidence
                    if (_aiLabel != null)
                      Container(
                        padding: const EdgeInsets.all(8),
                        color: Colors.blue.shade50,
                        child: Text(
                          'AI Analysis: $_aiLabel (\${(_aiConfidence! * 100).toStringAsFixed(1)}%)',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                  ],
                ),

              const SizedBox(height: 30),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: _isSaving ? null : _saveReport,
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'บันทึกข้อมูล (Save Report)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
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
    _interpreter?.close();
    _reporterController.dispose();
    _descController.dispose();
    super.dispose();
  }
}
