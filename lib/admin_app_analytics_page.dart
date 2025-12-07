// In C:/NasabNet/lib/admin_app_analytics_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AppAnalyticsPage extends StatefulWidget {
  const AppAnalyticsPage({super.key});

  @override
  State<AppAnalyticsPage> createState() => _AppAnalyticsPageState();
}

class _AppAnalyticsPageState extends State<AppAnalyticsPage> {
  late final Future<Map<String, dynamic>> _analyticsFuture;

  @override
  void initState() {
    super.initState();
    _analyticsFuture = _calculateAppAnalytics();
  }

  // The core logic for calculating our app health metrics
  Future<Map<String, dynamic>> _calculateAppAnalytics() async {
    final usersSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .get();
    final allUsers = usersSnapshot.docs;

    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final thirtyDaysAgo = now.subtract(const Duration(days: 30));

    // Calculate user growth
    final newUsersThisWeek = allUsers.where((doc) {
      final timestamp = doc.data()['createdAt'] as Timestamp?;
      return timestamp != null && timestamp.toDate().isAfter(sevenDaysAgo);
    }).length;

    final newUsersThisMonth = allUsers.where((doc) {
      final timestamp = doc.data()['createdAt'] as Timestamp?;
      return timestamp != null && timestamp.toDate().isAfter(thirtyDaysAgo);
    }).length;

    // Calculate role distribution
    int adminCount = 0;
    int editorCount = 0;
    int userCount = 0;

    for (var doc in allUsers) {
      final role = doc.data()['role'] as String?;
      switch (role) {
        case 'admin':
          adminCount++;
          break;
        case 'editor':
          editorCount++;
          break;
        default:
          userCount++;
          break;
      }
    }

    return {
      'totalUsers': allUsers.length,
      'newThisWeek': newUsersThisWeek,
      'newThisMonth': newUsersThisMonth,
      'admins': adminCount,
      'editors': editorCount,
      'users': userCount,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('App Health & Growth'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _analyticsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: Text('No analytics data available.'));
          }

          final data = snapshot.data!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'User Growth',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _AnalyticsStatCard(
                        label: 'New This Week',
                        value: data['newThisWeek'].toString(),
                        icon: Icons.calendar_view_week_outlined,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AnalyticsStatCard(
                        label: 'New This Month',
                        value: data['newThisMonth'].toString(),
                        icon: Icons.calendar_month_outlined,
                        color: Colors.cyan,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Role Distribution',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _AnalyticsStatCard(
                  label: 'Total Users',
                  value: data['totalUsers'].toString(),
                  icon: Icons.groups_outlined,
                  color: Colors.blue,
                  isLarge: true,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _AnalyticsStatCard(
                        label: 'Admins',
                        value: data['admins'].toString(),
                        icon: Icons.shield_outlined,
                        color: Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AnalyticsStatCard(
                        label: 'Editors',
                        value: data['editors'].toString(),
                        icon: Icons.edit_note_outlined,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// A reusable card for displaying individual stats
class _AnalyticsStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isLarge;

  const _AnalyticsStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isLarge ? 18 : 14,
                    color: Colors.grey.shade700,
                  ),
                ),
                Icon(icon, color: color, size: isLarge ? 32 : 24),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: isLarge ? 40 : 32,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}