// In C:/NasabNet/lib/signup_page.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import './app_router.dart';
import 'main.dart';

// Enum to represent password strength levels
enum PasswordStrength {
  empty,
  weak,
  medium,
  strong,
}

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isPasswordVisible = false;
  bool _isLoading = false;
  PasswordStrength _strength = PasswordStrength.empty;

  // --- Password Strength Checklist Variables ---
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;
  bool _hasMinLength = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_checkPasswordStrength);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // --- Real-time Password Strength Checking Logic ---
  void _checkPasswordStrength() {
    String password = _passwordController.text;
    int score = 0;

    // Update checklist
    setState(() {
      _hasUppercase = password.contains(RegExp(r'[A-Z]'));
      _hasLowercase = password.contains(RegExp(r'[a-z]'));
      _hasNumber = password.contains(RegExp(r'[0-9]'));
      _hasSpecialChar = password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
      _hasMinLength = password.length >= 8;

      if (_hasUppercase) score++;
      if (_hasLowercase) score++;
      if (_hasNumber) score++;
      if (_hasSpecialChar) score++;
      if (_hasMinLength) score++;

      if (password.isEmpty) {
        _strength = PasswordStrength.empty;
      } else if (score < 3) {
        _strength = PasswordStrength.weak;
      } else if (score < 5) {
        _strength = PasswordStrength.medium;
      } else {
        _strength = PasswordStrength.strong;
      }
    });
  }

  // --- Firebase Signup Logic ---
  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    if (_strength == PasswordStrength.weak || _strength == PasswordStrength.empty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please use a stronger password.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // --- START OF FIX ---
      // 2. Create the corresponding user document in Firestore
      final User? newUser = userCredential.user;
      if (newUser != null) {
        final email = newUser.email ?? "";
        String userRole = 'editor'; // Default role
        if (email.endsWith('@aquakey.my')) {
          userRole = 'admin';
        }
        await FirebaseFirestore.instance.collection('users').doc(newUser.uid).set({
          'uid': newUser.uid,
          'email': newUser.email,
          'createdAt': FieldValue.serverTimestamp(),
          'role': userRole, // Or your default role
          'hasFamilyTree': false, // IMPORTANT: Set the initial state to false
        });
        isAppUnlocked = true;
      }

      // GoRouter redirect will handle navigation to the home page
    } on FirebaseAuthException catch (e) {
      String message = "An error occurred during sign up.";
      if (e.code == 'weak-password') {
        message = 'The password provided is too weak.';
      } else if (e.code == 'email-already-in-use') {
        message = 'An account already exists for that email.';
      }
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }

    if(mounted) setState(() => _isLoading = false);
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 80),
                const Icon(Icons.family_restroom, size: 80, color: Colors.green),
                const SizedBox(height: 16),
                const Text('Create Your Account', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 48),

                // Email Field
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined), border: OutlineInputBorder()),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v!.isEmpty || !v.contains('@') ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 20),

                // Password Field
                TextFormField(
                  controller: _passwordController,
                  obscureText: !_isPasswordVisible,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_isPasswordVisible ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                    ),
                  ),
                  validator: (v) => v!.isEmpty ? 'Please enter a password' : null,
                ),
                const SizedBox(height: 12),

                // --- NEW: Password Strength Indicator ---
                PasswordStrengthIndicator(strength: _strength),
                const SizedBox(height: 12),

                // --- NEW: Password Checklist ---
                PasswordChecklist(
                  hasUppercase: _hasUppercase,
                  hasLowercase: _hasLowercase,
                  hasNumber: _hasNumber,
                  hasSpecialChar: _hasSpecialChar,
                  hasMinLength: _hasMinLength,
                ),
                const SizedBox(height: 20),

                // Confirm Password Field
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: !_isPasswordVisible,
                  decoration: const InputDecoration(labelText: 'Confirm Password', prefixIcon: Icon(Icons.lock_outline), border: OutlineInputBorder()),
                  validator: (v) => v != _passwordController.text ? "Passwords don't match" : null,
                ),
                const SizedBox(height: 32),

                // Sign Up Button
                ElevatedButton(
                  onPressed: (_isLoading || _strength == PasswordStrength.weak) ? null : _signUp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                      : const Text('Sign Up'),
                ),
                const SizedBox(height: 24),

                // "Already have an account?" text
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Already have an account?"),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.login),
                      child: const Text('Login', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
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


// --- WIDGET: Password Strength Indicator Bar ---
class PasswordStrengthIndicator extends StatelessWidget {
  final PasswordStrength strength;
  const PasswordStrengthIndicator({super.key, required this.strength});

  @override
  Widget build(BuildContext context) {
    String strengthText = "Empty";
    Color strengthColor = Colors.grey;
    double strengthValue = 0.0;

    switch (strength) {
      case PasswordStrength.empty:
        strengthText = 'Empty'; strengthColor = Colors.grey; strengthValue = 0.0; break;
      case PasswordStrength.weak:
        strengthText = 'Weak'; strengthColor = Colors.red; strengthValue = 0.25; break;
      case PasswordStrength.medium:
        strengthText = 'Medium'; strengthColor = Colors.orange; strengthValue = 0.6; break;
      case PasswordStrength.strong:
        strengthText = 'Strong'; strengthColor = Colors.green; strengthValue = 1.0; break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Strength: $strengthText', style: TextStyle(color: strengthColor, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: strengthValue,
          backgroundColor: Colors.grey[300],
          color: strengthColor,
          minHeight: 8,
        ),
      ],
    );
  }
}

// --- WIDGET: Password Checklist ---
class PasswordChecklist extends StatelessWidget {
  final bool hasUppercase, hasLowercase, hasNumber, hasSpecialChar, hasMinLength;
  const PasswordChecklist({super.key, required this.hasUppercase, required this.hasLowercase, required this.hasNumber, required this.hasSpecialChar, required this.hasMinLength});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ChecklistItem(label: 'At least 8 characters', isMet: hasMinLength),
        _ChecklistItem(label: 'Contains an uppercase letter (A-Z)', isMet: hasUppercase),
        _ChecklistItem(label: 'Contains a number (0-9)', isMet: hasNumber),
        _ChecklistItem(label: 'Contains a special character (!@#\$...)', isMet: hasSpecialChar),
      ],
    );
  }
}

// --- Helper for the Checklist ---
class _ChecklistItem extends StatelessWidget {
  final String label;
  final bool isMet;
  const _ChecklistItem({required this.label, required this.isMet});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(isMet ? Icons.check_circle : Icons.circle_outlined, color: isMet ? Colors.green : Colors.grey, size: 18),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: isMet ? Colors.black : Colors.grey, decoration: isMet ? TextDecoration.none : TextDecoration.none)),
      ],
    );
  }
}
