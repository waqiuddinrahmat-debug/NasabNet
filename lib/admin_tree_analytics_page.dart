// In C:/NasabNet/lib/admin_tree_analytics_page.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TreeAnalyticsPage extends StatefulWidget {
  const TreeAnalyticsPage({super.key});

  @override
  State<TreeAnalyticsPage> createState() => _TreeAnalyticsPageState();
}

class _TreeAnalyticsPageState extends State<TreeAnalyticsPage> {
  // Use a Future to hold the calculated analytics data.
  late final Future<Map<String, dynamic>> _analyticsFuture;

  @override
  void initState() {
    super.initState();
    _analyticsFuture = _calculateAnalytics();
  }

  // This is the core logic function
  Future<Map<String, dynamic>> _calculateAnalytics() async {
    final db = FirebaseFirestore.instance;

    // 1. Get all users
    final usersSnapshot = await db.collection('users').get();
    final totalUsers = usersSnapshot.docs.length;

    // 2. Count users with a family tree
    final usersWithTree = usersSnapshot.docs
        .where((doc) => doc.data()['hasFamilyTree'] == true)
        .length;

    // 3. Get all family members to calculate tree sizes
    final membersSnapshot = await db.collection('family_members').get();
    final totalMembers = membersSnapshot.docs.length;

    // 4. Group members by their owner to find tree sizes
    final Map<String, int> treeSizes = {};
    for (var doc in membersSnapshot.docs) {
      final ownerId = doc.data()['owner_uid'] as String?;
      if (ownerId != null) {
        treeSizes.update(ownerId, (count) => count + 1, ifAbsent: () => 1);
      }
    }

    // 5. Calculate statistics from the tree sizes
    final averageSize = treeSizes.isNotEmpty
        ? totalMembers / treeSizes.length
        : 0.0;
    final largestTree = treeSizes.values.fold(
        0, (max, current) => current > max ? current : max);

    return {
      'totalUsers': totalUsers,
      'usersWithTree': usersWithTree,
      'totalMembers': totalMembers,
      'averageSize': averageSize,
      'largestTree': largestTree,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tree Analytics & Health'),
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
            return const Center(child: Text('No data to analyze.'));
          }

          final data = snapshot.data!;
          final treeAdoptionRate = data['totalUsers'] > 0
              ? (data['usersWithTree'] / data['totalUsers']) * 100
              : 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _AnalyticsCard(
                  title: 'Tree Adoption',
                  value: '${treeAdoptionRate.toStringAsFixed(1)}%',
                  subtitle: '${data['usersWithTree']} of ${data['totalUsers']} users',
                  icon: Icons.group_add_outlined,
                  color: Colors.green,
                ),
                _AnalyticsCard(
                  title: 'Largest Tree Size',
                  value: data['largestTree'].toString(),
                  subtitle: 'members in a single tree',
                  icon: Icons.trending_up,
                  color: Colors.blue,
                ),
                _AnalyticsCard(
                  title: 'Average Tree Size',
                  value: data['averageSize'].toStringAsFixed(1),
                  subtitle: 'members per tree',
                  icon: Icons.pie_chart_outline,
                  color: Colors.orange,
                ),
                _AnalyticsCard(
                  title: 'Total People Stored',
                  value: data['totalMembers'].toString(),
                  subtitle: 'across all family trees',
                  icon: Icons.storage_outlined,
                  color: Colors.purple,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// A helper widget to display each statistic in a nice card format
class _AnalyticsCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _AnalyticsCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}