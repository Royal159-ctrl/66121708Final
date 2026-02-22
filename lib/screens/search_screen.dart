import 'package:flutter/material.dart';
import 'dart:io';
import '../database_helper.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  // 5.4 Dropdown for Severity filter (High, Medium, Low)
  String _selectedSeverity = 'All';
  final List<String> _severityOptions = ['All', 'High', 'Medium', 'Low'];

  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoading = false;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    // Initially load all
    _performSearch();
  }

  // 5.2, 5.3, 5.5, 5.7 Combined Search & Filter Execution
  Future<void> _performSearch() async {
    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });

    final query = _searchController.text.trim();
    final results = await DatabaseHelper.instance.searchIncidents(
      query,
      _selectedSeverity,
    );

    setState(() {
      _searchResults = results;
      _isLoading = false;
    });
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
        title: const Text('Search & Filter'),
      ),
      body: Column(
        children: [
          // --- Filter Header Section ---
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      labelText: 'Search (Name/Desc)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) =>
                        _performSearch(), // 5.1 Real-time searching
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: DropdownButtonFormField<String>(
                    value: _selectedSeverity,
                    decoration: const InputDecoration(
                      labelText: 'Severity',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 15,
                      ),
                    ),
                    items: _severityOptions.map((String severity) {
                      return DropdownMenuItem<String>(
                        value: severity,
                        child: Text(
                          severity,
                          style: const TextStyle(fontSize: 14),
                        ),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedSeverity = newValue;
                        });
                        _performSearch(); // Refresh results with new severity
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // --- Results Section ---
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : (_hasSearched && _searchResults.isEmpty)
                // 5.8 Show "No records found" message
                ? const Center(
                    child: Text(
                      'No records found',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _searchResults.length,
                    itemBuilder: (context, index) {
                      // 5.6 UI updates correctly based on combined query result
                      final incident = _searchResults[index];
                      final photoPath = incident['evidence_photo'] as String?;
                      final severity = incident['severity'];

                      Color severityColor = Colors.grey;
                      if (severity == 'High') severityColor = Colors.red;
                      if (severity == 'Medium') severityColor = Colors.orange;
                      if (severity == 'Low')
                        severityColor = Colors.yellow.shade700;

                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: ListTile(
                          leading: (photoPath != null && photoPath.isNotEmpty)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.file(
                                    File(photoPath),
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.broken_image,
                                      size: 50,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.image_not_supported, size: 50),
                          title: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  incident['reporter_name'] ?? 'Unknown',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: severityColor.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: severityColor),
                                ),
                                child: Text(
                                  severity,
                                  style: TextStyle(
                                    color: severityColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                incident['description'] ?? 'No description',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '\${incident["station_name"]} | \${incident["type_name"]}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.blueGrey,
                                ),
                              ),
                            ],
                          ),
                          isThreeLine: true,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
