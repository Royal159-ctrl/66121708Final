import 'package:flutter/material.dart';
import '../database_helper.dart';
import '../models/polling_station.dart';
import 'edit_station_screen.dart';

class StationListScreen extends StatefulWidget {
  const StationListScreen({super.key});

  @override
  State<StationListScreen> createState() => _StationListScreenState();
}

class _StationListScreenState extends State<StationListScreen> {
  List<PollingStation> _stations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStations();
  }

  Future<void> _loadStations() async {
    setState(() => _isLoading = true);
    final stations = await DatabaseHelper.instance.getAllPollingStations();
    setState(() {
      _stations = stations;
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
        title: const Text('Edit Polling Stations'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _stations.length,
              itemBuilder: (context, index) {
                final station = _stations[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: ListTile(
                    // 3.1 List UI of stations
                    title: Text(
                      station.stationName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('\${station.zone}, \${station.province}'),
                    trailing: const Icon(Icons.edit, color: Colors.blue),
                    onTap: () async {
                      // 3.1 Tap to open edit form
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditStationScreen(station: station),
                        ),
                      );

                      // 3.8 Ensure list refreshes instantly upon returning
                      if (result == true) {
                        _loadStations();
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}
