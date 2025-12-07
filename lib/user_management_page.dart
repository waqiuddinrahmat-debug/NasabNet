// In C:/NasabNet/lib/user_management_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart'; // For date formatting

class UserManagementPage extends StatefulWidget {
  const UserManagementPage({super.key});

  @override
  State<UserManagementPage> createState() => _UserManagementPageState();
}

class _UserManagementPageState extends State<UserManagementPage> {
  // A future to hold the list of users from Firestore
  late final Future<QuerySnapshot> _usersFuture;

  @override
  void initState() {
    super.initState();
    // Fetch all documents from the 'users' collection, ordered by creation date
    _usersFuture = FirebaseFirestore.instance
        .collection('users')
        .orderBy('createdAt', descending: true)
        .get();
  }

  // Helper to get a color based on user role
  Color _getRoleColor(String role) {
    switch (role) {
      case 'admin':
        return Colors.red.shade700;
      case 'editor':
        return Colors.blue.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  // Helper to format the timestamp
  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    // Using the intl package for robust date formatting
    return DateFormat.yMMMd().add_jm().format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Management'),
        backgroundColor: Colors.blue.shade700, // Match the admin theme
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<QuerySnapshot>(
        future: _usersFuture,
        builder: (context, snapshot) {
          // Show a loading spinner while data is being fetched
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // Show an error message if something went wrong
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          // Show a message if no users are found
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No users found.'));
          }

          // If data is available, display it in a ListView
          final users = snapshot.data!.docs;

          return ListView.separated(
            itemCount: users.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final userDoc = users[index];
              // Use .get() for safer access to fields that might be null
              final String email = userDoc.get('email') ?? 'No email';
              final String role = userDoc.get('role') ?? 'user';
              final Timestamp? createdAt = userDoc.get('createdAt');

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: _getRoleColor(role),
                  child: Text(
                    role.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(email),
                subtitle: Text('Joined: ${_formatTimestamp(createdAt)}'),
                // The trailing part displays the role in a styled chip
                trailing: Chip(
                  label: Text(
                    role,
                    style: const TextStyle(color: Colors.white),
                  ),
                  backgroundColor: _getRoleColor(role),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              );
            },
          );
        },
      ),
    );
  }
}