import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/driver/home_screen.dart';
import 'screens/admin/dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://kldsshdoiivclyecwuat.supabase.co',
    anonKey: 'sb_publishable_BpvIl53h19C2jShT_RqEiQ_2Wg0CMpc',
  );

  final prefs = await SharedPreferences.getInstance();
  final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
  final role = prefs.getString('role');
  final userDataStr = prefs.getString('userData');

  Widget initialScreen = const AuthScreen();

  if (isLoggedIn && role != null && userDataStr != null) {
    try {
      final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
      if (role == 'driver') {
        initialScreen = DriverHomeScreen(userData: userData);
      } else if (role == 'admin') {
        initialScreen = AdminDashboardScreen(adminData: userData);
      }
    } catch (e) {
      // If parsing fails, fall back to AuthScreen
    }
  }

  runApp(MyApp(initialScreen: initialScreen));
}

class MyApp extends StatelessWidget {
  final Widget initialScreen;
  const MyApp({super.key, required this.initialScreen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EV Cars Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00FF87), // Electric green
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
      ),
      home: initialScreen,
    );
  }
}
