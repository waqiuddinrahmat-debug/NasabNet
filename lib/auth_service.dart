// lib/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'main.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  User? _user;

  AuthService() {
    // Listen to authentication state changes
    _firebaseAuth.authStateChanges().listen(_onAuthStateChanged);
  }

  User? get currentUser => _user;
  bool get isLoggedIn => _user != null;

  void _onAuthStateChanged(User? user) {
    _user = user;
    // Notify listeners (like GoRouter) that the auth state has changed.
    notifyListeners();
  }

  // You can add your login/signup/logout methods here later
  Future<void> login(String email, String password) async {
    // Your firebase login logic will go here
  }

  Future<void> logout() async {
    await _firebaseAuth.signOut();
    isAppUnlocked = false;
  }

  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    // Also reset the global unlocked state. This is crucial.
    isAppUnlocked = false;
    // The authStateChanges listener will automatically handle the rest.
  }
}
