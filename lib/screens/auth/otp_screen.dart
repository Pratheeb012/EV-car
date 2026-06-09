import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_screen.dart';
import '../driver/home_screen.dart';
import '../admin/dashboard_screen.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final bool isSignup;

  // Signup data to insert after verification
  final String? name;
  final String? password;
  final bool? isDriverSignup;

  // Login data to route after verification
  final Map<String, dynamic>? userData;
  final Map<String, dynamic>? adminData;
  final bool? isDriverLogin;

  const OtpScreen({
    super.key,
    required this.email,
    required this.isSignup,
    this.name,
    this.password,
    this.isDriverSignup,
    this.userData,
    this.adminData,
    this.isDriverLogin,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otpController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();

    if (otp.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter the OTP')));
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Verify the OTP using our Python Backend
      final response = await http.post(
        Uri.parse('http://10.206.69.236:5000/verify-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': widget.email, 'otp': otp}),
      );

      if (response.statusCode != 200) {
        throw Exception('Invalid OTP or verification failed: ${response.body}');
      }

      if (!mounted) return;

      // OTP is valid!
      if (widget.isSignup) {
        // Insert into our custom tables just like before
        if (widget.isDriverSignup!) {
          // Get available admin first
          final adminRes = await http.get(Uri.parse('http://10.206.69.236:5000/get-available-admin'));
          
          if (adminRes.statusCode != 200) {
            final errorData = jsonDecode(adminRes.body);
            throw Exception(errorData['error'] ?? 'No admin is free right now.');
          }
          
          final adminId = jsonDecode(adminRes.body)['admin_id'];

          // Find the last driver_id
          final lastDriverRes = await Supabase.instance.client
              .from('drivers')
              .select('driver_id')
              .order('driver_id', ascending: false)
              .limit(1);
          
          String newDriverId = 'D0041';
          if (lastDriverRes.isNotEmpty && lastDriverRes.first['driver_id'] != null) {
            final lastId = lastDriverRes.first['driver_id'] as String;
            if (lastId.startsWith('D')) {
              final numPart = int.tryParse(lastId.substring(1)) ?? 40;
              final nextNum = (numPart >= 40 ? numPart : 40) + 1;
              newDriverId = 'D${nextNum.toString().padLeft(4, '0')}';
            }
          }

          await Supabase.instance.client.from('drivers').insert({
            'full_name': widget.name,
            'mobile_number': widget.email, // using the mobile_number column for email
            'password': widget.password,
            'admin_id': adminId,
            'driver_id': newDriverId,
          });
        } else {
          // It's an admin signup
          // Find the last admin_id
          final lastAdminRes = await Supabase.instance.client
              .from('admins')
              .select('admin_id')
              .order('admin_id', ascending: false)
              .limit(1);
          
          String newAdminId = 'A011';
          if (lastAdminRes.isNotEmpty && lastAdminRes.first['admin_id'] != null) {
            final lastId = lastAdminRes.first['admin_id'] as String;
            if (lastId.startsWith('A')) {
              final numPart = int.tryParse(lastId.substring(1)) ?? 10;
              final nextNum = (numPart >= 10 ? numPart : 10) + 1;
              newAdminId = 'A${nextNum.toString().padLeft(3, '0')}';
            }
          }

          await Supabase.instance.client.from('admins').insert({
            'mobile_number': widget.email,
            'admin_email': widget.email,
            'password': widget.password,
            'admin_id': newAdminId,
          });
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Email verified! Account created successfully. Please sign in.',
            ),
          ),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const AuthScreen()),
          (route) => false,
        );
      } else {
        // It's a login flow, route to the correct dashboard
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email verified! Logging in...')),
        );

        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);

        if (widget.isDriverLogin!) {
          await prefs.setString('role', 'driver');
          await prefs.setString('userData', jsonEncode(widget.userData));

          if (!mounted) return;
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  DriverHomeScreen(userData: widget.userData!),
            ),
            (route) => false,
          );
        } else {
          await prefs.setString('role', 'admin');
          await prefs.setString('userData', jsonEncode(widget.adminData));

          if (!mounted) return;
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  AdminDashboardScreen(adminData: widget.adminData!),
            ),
            (route) => false,
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification Failed: ${e.toString()}')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F7FA),
        primaryColor: const Color(0xFF0056FF),
        colorScheme: const ColorScheme.light(primary: Color(0xFF0056FF)),
        textTheme: GoogleFonts.interTextTheme(),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    const Text(
                      'Verify Email',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'We sent a 6-digit code to ${widget.email}. Please enter it below to verify your email address.',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 40),

                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: TextField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          letterSpacing: 8,
                          fontWeight: FontWeight.bold,
                        ),
                        decoration: InputDecoration(
                          hintText: '000000',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade300,
                            letterSpacing: 8,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 20,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _verifyOtp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0056FF),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Verify OTP',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
