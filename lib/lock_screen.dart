// lib/lock_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import './app_router.dart'; // To use our route constants
import './main.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final LocalAuthentication auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    // Immediately attempt to authenticate when the screen loads.
    // Using a short delay to ensure the UI is ready.
    Future.delayed(const Duration(milliseconds: 200), _authenticate);
  }

  Future<void> _authenticate() async {
    bool didAuthenticate = false;
    try {
      didAuthenticate = await auth.authenticate(
        localizedReason: 'Please authenticate to unlock NasabNet',
        options: const AuthenticationOptions(
          biometricOnly: true, // Only allow fingerprint/face
          stickyAuth: true, // Keep prompt open
        ),
      );
    } on PlatformException catch (e) {
      print("Authentication error: $e");
      // Optionally handle specific errors, e.g., if biometrics are not enrolled.
    }

    // If authentication is successful, navigate to the home page.
    if (mounted && didAuthenticate) {
      // Use context.go to replace the lock screen with the home screen.
      setState(() {
        isAppUnlocked = true;
      });
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    // This is the UI the user sees while the biometric prompt is active.
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 80, color: Colors.grey),
            const SizedBox(height: 24),
            const Text(
              'NasabNet is Locked',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Please authenticate to continue.',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 40),
            OutlinedButton.icon(
              onPressed: _authenticate,
              // Allow user to manually trigger the prompt again
              icon: const Icon(Icons.fingerprint),
              label: const Text('Unlock with Biometrics'),
            ),
          ],
        ),
      ),
    );
  }
}