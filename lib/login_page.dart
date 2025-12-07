// lib/login_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import './app_router.dart';
import 'main.dart'; // To use AppRoutes for navigation

class LoginPage extends StatefulWidget {
  final String? maintenance;
  const LoginPage({super.key, this.maintenance});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Use TextEditingControllers to get the text from the input fields
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // A GlobalKey to validate the form
  final _formKey = GlobalKey<FormState>();

  // A boolean to toggle password visibility
  bool _isPasswordVisible = false;
  bool _isLoading = false;

  @override
  void dispose() {
    // Clean up the controllers when the widget is disposed
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return; // If form is not valid, don't do anything
    }

    setState(() {
      _isLoading = true; // Start loading
    });

    try {
      final email = _emailController.text;
      final password = _passwordController.text;

      // This is the Firebase login logic
      final userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,password: password,
      );
      if (userCredential.user != null) {
        final userDocRef = FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid);
        final userDoc = await userDocRef.get();

        if (!userDoc.exists) {
          // The document is missing! Create it now.
          await userDocRef.set({
            'uid': userCredential.user!.uid,
            'email': userCredential.user!.email,
            'createdAt': FieldValue.serverTimestamp(),
            'role': 'editor', // Default to 'editor' for older accounts
            'hasFamilyTree': false,
          });
        }
      }
      isAppUnlocked = true;
      // If login is successful, GoRouter's redirect logic will handle navigation automatically.

    } on FirebaseAuthException catch (e) {
      // Handle Firebase-specific errors
      String errorMessage = 'An error occurred. Please check your credentials.';
      if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential') {
        errorMessage = 'Incorrect email or password.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } catch (e) {
      // Handle any other generic errors
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('An unexpected error occurred.'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false; // Stop loading
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMaintenance = widget.maintenance == 'true';
    return Scaffold(
      // Use a single child scroll view to prevent overflow on smaller screens
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Add some spacing from the top of the screen
                const SizedBox(height: 80),

                // App Logo or Title
                Icon(
                  Icons.family_restroom, // Or your app's logo icon
                  size: 80,
                  color: Colors.green,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Welcome to NasabNet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sign in to continue',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 48),

                if (isMaintenance)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 24, top: 40),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade300),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Colors.orange),
                        SizedBox(width: 12),
                        Expanded(child: Text("The app is currently under maintenance. Please try again later.")),
                      ],
                    ),
                  ),

                // Email Text Field
                TextFormField(
                  controller: _emailController,
                  readOnly: isMaintenance,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your email';
                    }
                    if (!RegExp(r'\S+@\S+\.\S+').hasMatch(value)) {
                      return 'Please enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Password Text Field
                TextFormField(
                  controller: _passwordController,
                  readOnly: isMaintenance,
                  obscureText: !_isPasswordVisible,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    // Add an icon to toggle password visibility
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isPasswordVisible
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() {
                          _isPasswordVisible = !_isPasswordVisible;
                        });
                      },
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your password';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                // Login Button
                ElevatedButton(
                    onPressed: (_isLoading || isMaintenance) ? null : _login, // Disable button when loading
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  // Show a spinner when loading, otherwise show text
                  child: _isLoading
                      ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                  )
                      : const Text('Login'),
                ),
                const SizedBox(height: 24),

                // "Don't have an account?" text and Sign Up button
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Don't have an account?",
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    TextButton(
                      onPressed: isMaintenance ? null : () => context.go(AppRoutes.signup),
                      child: const Text(
                        'Sign Up',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
