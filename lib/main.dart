import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'database_helper.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Try to initialize Firebase
  try {
    await Firebase.initializeApp();
  } catch (e) {
    print("Warning: Firebase could not be initialized. Missing google-services.json?");
    print(e.toString());
  }

  // Ensure SQLite is set up
  final dbHelper = DatabaseHelper.instance;
  await dbHelper.database; // Trigger onCreate if it doesn't exist

  runApp(const ElectionWatchApp());
}

class ElectionWatchApp extends StatelessWidget {
  const ElectionWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Election Watch',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E88E5), // A professional blue
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 2,
        ),
      ),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
