import 'package:flutter/material.dart';
import 'dart:io';
import '../database_helper.dart';

class IncidentListScreen extends StatefulWidget {
  const IncidentListScreen({super.key});

  @override
  State<IncidentListScreen> createState() => _IncidentListScreenState();
}

class _IncidentListScreenState extends State<IncidentListScreen> {
  List<Map<String, dynamic>> _incidents = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadIncidents();
  }

  Future<void> _loadIncidents() async {
    setState(() => _isLoading = true);
    // 4.1, 4.2, 4.3 Load incidents with JOIN queries for actual names
    final list = await DatabaseHelper.instance.getIncidentsWithDetails();
    setState(() {
      _incidents = list;
      _isLoading = false;
    });
  }

  Future<void> _confirmDelete(int id) async {
    // 4.6 Show confirmation dialog before deleting
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm Delete'),
          content: const Text(
            'Are you sure you want to delete this incident report?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      // 4.7 Execute SQL DELETE
      await DatabaseHelper.instance.deleteIncident(id);
      // 4.8 State refresh (removes from list instantly)
      _loadIncidents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incident deleted successfully.')),
        );
      }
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
        title: const Text('My Incident List'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _incidents.isEmpty
          ? const Center(child: Text('No incidents reported yet.'))
          : ListView.builder(
              itemCount: _incidents.length,
              itemBuilder: (context, index) {
                final incident = _incidents[index];
                final photoPath = incident['evidence_photo'] as String?;

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: ListTile(
                    // 4.4 Show image thumbnail if evidence_photo exists
                    leading: (photoPath != null && photoPath.isNotEmpty)
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.file(
                              File(photoPath),
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.broken_image, size: 50),
                            ),
                          )
                        : const Icon(Icons.image_not_supported, size: 50),
                    // 4.2 Display actual "Station Name"
                    title: Text(
                      incident['station_name'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    // 4.3 Display actual "Violation Type Name"
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(incident['type_name']),
                        Text(
                          incident['timestamp'] ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        if (incident['ai_result'] != null)
                          Text(
                            'AI: \${incident["ai_result"]} (\${((incident["ai_confidence"] ?? 0) * 100).toStringAsFixed(1)}%)',
                            style: const TextStyle(
                              color: Colors.blue,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    isThreeLine: true,
                    // 4.5 Add Delete button/icon
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _confirmDelete(incident['report_id']),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
