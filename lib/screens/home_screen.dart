import 'package:flutter/material.dart';
import '../database_helper.dart';
import 'report_screen.dart';
import 'station_list_screen.dart';
import 'incident_list_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _offlineCount = 0;
  List<Map<String, dynamic>> _topStations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    
    // 1.3 & 1.4 & 1.5 The db connection automatically initializes sqlite 
    // and inserts default data if it doesn't exist via DatabaseHelper._initDB
    final count = await DatabaseHelper.instance.getIncidentCount();
    final top = await DatabaseHelper.instance.getTopComplainedStations();

    setState(() {
      _offlineCount = count;
      _topStations = top;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Election Watch Dashboard'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // --- Dashboard Stats Section ---
                    Card(
                      elevation: 4,
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          children: [
                            const Text(
                              'Total Offline Incidents',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '$_offlineCount',
                              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Text(
                      'Top 3 Complained Stations',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    if (_topStations.isEmpty)
                      const Center(child: Text("No complaints yet."))
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _topStations.length,
                        itemBuilder: (context, index) {
                          final station = _topStations[index];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(child: Text('${index + 1}')),
                              title: Text(station['station_name']),
                              trailing: Text(
                                '${station['complaint_count']} cases',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                              ),
                            ),
                          );
                        },
                      ),
                    
                    const SizedBox(height: 30),
                    const Divider(),
                    const SizedBox(height: 10),

                    // --- 1.1 Navigation Menu Section ---
                    const Text(
                      'Menu Options',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    
                    _buildMenuButton(
                      context,
                      icon: Icons.report_problem,
                      label: 'Report New Incident',
                      onTap: () {
                        // 1.2 Back navigation handled natively by Navigator.push
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ReportScreen()),
                        ).then((_) => _loadDashboardData()); // Refresh on return
                      },
                    ),
                    const SizedBox(height: 10),
                    
                    _buildMenuButton(
                      context,
                      icon: Icons.list_alt,
                      label: 'My Incident List',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const IncidentListScreen()),
                        ).then((_) => _loadDashboardData());
                      },
                    ),
                    const SizedBox(height: 10),
                    
                    _buildMenuButton(
                      context,
                      icon: Icons.edit_location_alt,
                      label: 'Edit Polling Stations',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const StationListScreen()),
                        ).then((_) => _loadDashboardData());
                      },
                    ),
                    const SizedBox(height: 10),
                    
                    _buildMenuButton(
                      context,
                      icon: Icons.search,
                      label: 'Search & Filter',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SearchScreen()),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildMenuButton(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        alignment: Alignment.centerLeft,
      ),
      icon: Icon(icon, size: 28),
      label: Text(label, style: const TextStyle(fontSize: 16)),
      onPressed: onTap,
    );
  }
}
