// lib/profile_page.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';

import './app_router.dart'; // For navigation

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // --- STATE VARIABLES ---
  final LocalAuthentication auth = LocalAuthentication();
  final _joinCodeController = TextEditingController();

  // For profile data
  late Future<Map<String, dynamic>> _profileDataFuture;

  // For biometric feature
  bool _isBiometricSupported = false;
  bool _isBiometricEnabled = false;
  static const String biometricEnabledKey = 'biometric_enabled';

  @override
  void initState() {
    super.initState();
    // Load all necessary data when the page initializes
    _profileDataFuture = _fetchProfileData();
    _checkBiometricSupport();
    _loadBiometricPreference();
  }

  // --- DATA FETCHING & REFRESHING ---
  Future<Map<String, dynamic>> _fetchProfileData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception("User not logged in");

    final db = FirebaseFirestore.instance;
    final userDoc = await db.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    if (userData == null) throw Exception("User document not found.");

    String name = "No Name Set";
    String? profilePicUrl;

    final selfNodeId = userData['self_node_id'];
    if (selfNodeId != null) {
      final selfNodeDoc = await db.collection('family_members').doc(selfNodeId).get();
      if (selfNodeDoc.exists) {
        name = selfNodeDoc.data()?['name'] ?? name;
        profilePicUrl = selfNodeDoc.data()?['profile_pic_url'];
      }
    }

    return {
      'name': name,
      'email': user.email ?? 'No Email',
      'profile_pic_url': profilePicUrl,
      'role': userData['role'] ?? 'user',
    };
  }

  void _refreshProfile() {
    setState(() {
      _profileDataFuture = _fetchProfileData();
    });
  }

  void _showShareCodeDialog() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final shareCode = user.uid; // The user's UID is the unique share code

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Share Your Tree'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Share this code with a family member to give them read-only access to your tree."),
            const SizedBox(height: 24),
            Text(
              shareCode,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: shareCode));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copied to clipboard!')));
            },
            child: const Text('Copy Code'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _joinTreeWithCode() async {
    final code = _joinCodeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please enter a code.")));
      return;
    }

    // Show a confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Action'),
        content: const Text('This will replace your current tree (if any) and change your role to "user". This action cannot be undone. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Confirm', style: TextStyle(color: Colors.red.shade700))),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      // Call the Cloud Function
      final functions = FirebaseFunctions.instance;
      final result = await functions.httpsCallable('joinTree').call({'editorUid': code});

      // Show success message and refresh the page
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.data['message']), backgroundColor: Colors.green));
      _joinCodeController.clear();
      _refreshProfile(); // Refresh to show the new role and hide the join UI

    } on FirebaseFunctionsException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: ${e.message}"), backgroundColor: Colors.red));
    }
  }

  // --- BIOMETRIC LOGIC ---
  Future<void> _checkBiometricSupport() async {
    try {
      final isSupported = await auth.isDeviceSupported();
      if (mounted) setState(() => _isBiometricSupported = isSupported);
    } catch (e) {
      print("Error checking biometric support: $e");
    }
  }

  Future<void> _loadBiometricPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isBiometricEnabled = prefs.getBool(biometricEnabledKey) ?? false;
      });
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      // User is trying to ENABLE biometric lock
      bool didAuthenticate = false;
      try {
        didAuthenticate = await auth.authenticate(
          localizedReason: 'Please authenticate to enable biometric lock',
          options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
        );
      } catch (e) {
        print("Error during authentication: $e");
      }

      if (didAuthenticate) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(biometricEnabledKey, true);
        if (mounted) {
          setState(() => _isBiometricEnabled = true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Biometric lock enabled.'), backgroundColor: Colors.green),
          );
        }
      }
    } else {
      // User is turning it OFF
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(biometricEnabledKey, false);
      if (mounted) {
        setState(() => _isBiometricEnabled = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Biometric lock disabled.')),
        );
      }
    }
  }

  // --- IMAGE UPLOAD LOGIC ---
  Future<void> _uploadProfilePicture() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 70);

    if (image == null) return; // User cancelled

    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final selfNodeId = userDoc.data()?['self_node_id'];
      if (selfNodeId == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Create your family tree first to set a picture.")));
        return;
      }

      final storageRef = FirebaseStorage.instance.ref().child('profile_pics').child('$selfNodeId.jpg');
      await storageRef.putFile(File(image.path));
      final downloadUrl = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance.collection('family_members').doc(selfNodeId).update({'profile_pic_url': downloadUrl});

      _refreshProfile();

    } on FirebaseException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Upload failed: ${e.message}")));
    }
  }

  // --- LOGOUT LOGIC ---
  Future<void> _logout() async {
    final confirmLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Log Out')),
        ],
      ),
    );

    if (confirmLogout == true) {
      await FirebaseAuth.instance.signOut();
      // The router's redirect logic will handle navigation automatically.
    }
  }

  // --- NEW: Helper to show policy dialogs ---
  void _showInfoDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _profileDataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }
        if (!snapshot.hasData) {
          return const Center(child: Text("User data not found."));
        }

        final profileData = snapshot.data!;
        final String name = profileData['name'];
        final String email = profileData['email'];
        final String? profilePicUrl = profileData['profile_pic_url'];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    CircleAvatar(
                      radius: 80,
                      backgroundColor: Colors.grey.shade300,
                      backgroundImage: profilePicUrl != null ? NetworkImage(profilePicUrl) : null,
                      child: profilePicUrl == null ? Icon(Icons.person, size: 80, color: Colors.grey.shade800) : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: MediaQuery.of(context).size.width / 2 - 120, // Adjust position
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: Theme.of(context).primaryColor,
                        child: IconButton(
                          icon: const Icon(Icons.camera_alt, color: Colors.white, size: 28),
                          onPressed: _uploadProfilePicture,
                          tooltip: 'Upload Picture',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                Text(email, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
                const SizedBox(height: 32),
                if (profileData['role'] == 'editor')
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: const Icon(Icons.share, color: Colors.blue),
                      title: const Text('Share Tree', style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: const Text('Generate a code to share your tree'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showShareCodeDialog,
                    ),
                  ),

                if (profileData['role'] != 'admin' && profileData['role'] != 'user') // Show for default editors
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Join a Family Tree', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          const Text('If you have a code from a family member, enter it here.'),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _joinCodeController,
                            decoration: const InputDecoration(
                              labelText: 'Enter Share Code',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _joinTreeWithCode,
                            child: const Text('Join Tree'),
                          ),
                        ],
                      ),
                    ),
                  ),


                // --- Biometric Lock Setting ---
                if (_isBiometricSupported)
                  Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: const Icon(Icons.fingerprint),
                      title: const Text('Biometric Lock'),
                      subtitle: const Text('Secure the app on launch'),
                      trailing: Switch(
                        value: _isBiometricEnabled,
                        onChanged: _toggleBiometric,
                      ),
                    ),
                  ),

                const Divider(height: 40),

                // --- NEW: POLICY AND DEVELOPER SECTION ---
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    'Legal & Information',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.policy_outlined),
                        title: const Text('User Policy'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfoDialog(
                          'User Policy',
                          'Your data is stored securely and is only used for the functionality of this application. We do not share your personal information with third parties. All family tree data is owned and managed by you.',
                        ),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: const Text('Terms of Service'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfoDialog(
                          'Terms of Service',
                          'By using this app, you agree to be responsible for the accuracy of the data you input. The developers are not liable for any incorrect family tree information or its consequences.',
                        ),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.code_outlined),
                        title: const Text('Developer Policy'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showInfoDialog(
                          'Developer Policy',
                          'Developers must write secure, efficient, and documented code. All user data must be handled responsibly and kept confidential.Any bugs, vulnerabilities, or misuse must be reported immediately.',
                        ),
                      ),
                    ],
                  ),
                ),
                // --- END OF NEW SECTION ---

                const SizedBox(height: 30),

                // --- Logout Button ---
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: ElevatedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Log Out'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }
}
