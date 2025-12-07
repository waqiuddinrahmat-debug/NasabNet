// In C:/NasabNet/lib/system_settings_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SystemSettingsPage extends StatefulWidget {
  const SystemSettingsPage({super.key});

  @override
  State<SystemSettingsPage> createState() => _SystemSettingsPageState();
}

class _SystemSettingsPageState extends State<SystemSettingsPage> {
  // A future to fetch the current settings
  late Future<DocumentSnapshot> _settingsFuture;
  final settingsDocRef = FirebaseFirestore.instance
      .collection('app_settings')
      .doc('global');

  @override
  void initState() {
    super.initState();
    _settingsFuture = settingsDocRef.get();
  }

  Future<void> _updateMaintenanceMode(bool isEnabled) async {
    try {
      // Use `set` with `merge: true` to create the document if it doesn't exist
      await settingsDocRef.set(
        {'maintenance_enabled': isEnabled},
        SetOptions(merge: true),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Maintenance mode has been ${isEnabled ? "ENABLED" : "DISABLED"}.'),
            backgroundColor: isEnabled ? Colors.orange : Colors.green,
          ),
        );
        // Refresh the page state to reflect the change
        setState(() {
          _settingsFuture = settingsDocRef.get();
        });
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update settings: ${e.message}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('System Settings'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: _settingsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
                child: Text('Error loading settings: ${snapshot.error}'));
          }

          // Safely get the maintenance status, defaulting to false
          final bool isMaintenanceEnabled = (snapshot.data?.data() as Map<String, dynamic>?)?['maintenance_enabled'] ?? false;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: SwitchListTile(
                  title: const Text('Maintenance Mode',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    'When enabled, only admins can log in. Other users will see a maintenance message.',
                  ),
                  value: isMaintenanceEnabled,
                  onChanged: (newValue) => _updateMaintenanceMode(newValue),
                  secondary: Icon(
                    isMaintenanceEnabled
                        ? Icons.warning_amber_rounded
                        : Icons.gpp_good_outlined,
                    color: isMaintenanceEnabled ? Colors.orange : Colors.green,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
