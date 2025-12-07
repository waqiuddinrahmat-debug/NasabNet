// In C:/NasabNet/lib/admin_dashboard_page.dart

import 'package:flutter/material.dart';
import './app_router.dart';
import 'package:go_router/go_router.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    // We will reuse the UI components from HomeQuickActions but with different actions
    final cs = Theme
        .of(context)
        .colorScheme;
    final tileBg = Colors.blue.withOpacity(0.12);
    final tileIcon = Colors.blue.withOpacity(0.95);
    final tileText = cs.onSurface.withOpacity(0.9);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log Out',
            onPressed: () async {
              // Use the globally accessible authService instance from app_router.dart
              await authService.signOut();
              // The router's redirect will handle navigation.
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'App Administration',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Manage users, data, and application settings.',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            GridView.count(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.2,
              children: [
                _AdminActionTile(
                  label: 'User Management',
                  icon: Icons.manage_accounts,
                  background: tileBg,
                  iconColor: tileIcon,
                  textColor: tileText,
                  onTap: () {
                    context.push(AppRoutes.adminUsers);
                  },
                ),
                _AdminActionTile(
                  label: 'Tree Analytics',
                  icon: Icons.account_tree_outlined,
                  background: tileBg,
                  iconColor: tileIcon,
                  textColor: tileText,
                  onTap: () {
                    context.push(AppRoutes.adminTreeAnalytics);
                  },
                ),
                _AdminActionTile(
                  label: 'App Analytics',
                  icon: Icons.analytics_outlined,
                  background: tileBg,
                  iconColor: tileIcon,
                  textColor: tileText,
                  onTap: () {
                    context.push(AppRoutes.adminAppAnalytics);
                  },
                ),
                _AdminActionTile(
                  label: 'System Settings',
                  icon: Icons.settings_outlined,
                  background: tileBg,
                  iconColor: tileIcon,
                  textColor: tileText,
                  onTap: () {
                    context.push(
                        AppRoutes.adminSettings);
                    },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// A helper widget for the action tiles, similar to the one in HomeQuickActions
class _AdminActionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final Color iconColor;
  final Color textColor;
  final VoidCallback onTap;

  const _AdminActionTile({
    required this.label,
    required this.icon,
    required this.background,
    required this.iconColor,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 28, color: iconColor),
                ),
              ),
              const Spacer(),
              Text(
                label,
                style: TextStyle(fontWeight: FontWeight.w600, color: textColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}