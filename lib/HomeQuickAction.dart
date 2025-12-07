// lib/HomeQuickAction.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// --- THIS IS THE NEW STATEFUL WIDGET ---
class HomeQuickActions extends StatefulWidget {
  const HomeQuickActions({super.key});

  @override
  State<HomeQuickActions> createState() => _HomeQuickActionsState();
}

class _HomeQuickActionsState extends State<HomeQuickActions> {
  // Use a Future to hold our fetched profile data
  late final Future<Map<String, dynamic>> _profileDataFuture;

  @override
  void initState() {
    super.initState();
    // Fetch the data when the widget is first created
    _profileDataFuture = _fetchProfileData();
  }

  // --- THIS METHOD FETCHES THE USER'S NAME AND PROFILE PICTURE ---
  Future<Map<String, dynamic>> _fetchProfileData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      // Return default data if the user is somehow not logged in
      return {'name': 'User', 'profile_pic_url': null};
    }

    final db = FirebaseFirestore.instance;
    final userDoc = await db.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    if (userData == null) {
      return {'name': 'User', 'profile_pic_url': null};
    }

    String name = "User"; // Default name
    String? profilePicUrl;

    // Check if the user has a link to their node in the family tree
    final selfNodeId = userData['self_node_id'];
    if (selfNodeId != null) {
      final selfNodeDoc = await db.collection('family_members').doc(selfNodeId).get();
      if (selfNodeDoc.exists) {
        name = selfNodeDoc.data()?['name'] ?? name;
        profilePicUrl = selfNodeDoc.data()?['profile_pic_url'];
      }
    } else {
      // If there's no self_node_id, maybe the user's name is just their email prefix
      name = user.email?.split('@').first ?? 'User';
    }


    return {
      'name': name,
      'profile_pic_url': profilePicUrl,
    };
  }

  @override
  Widget build(BuildContext context) {
    // The rest of your build method remains the same, but we will modify the "Greeting Section"
    final cs = Theme.of(context).colorScheme;
    final tileBg = Colors.green.withOpacity(0.12);
    final tileIcon = Colors.green.withOpacity(0.95);
    final tileText = cs.onSurface.withOpacity(0.9);

    final items = <_ActionItem>[
      _ActionItem(
        label: 'Family Tree',
        icon: Icons.account_tree,
        route: '/tree',
      ),
      _ActionItem(
        label: 'Wali Finder',
        icon: Icons.verified_user,
        route: '/wali',
      ),
      _ActionItem(
        label: 'Mahram Checker',
        icon: Icons.handshake,
        route: '/mahram',
      ),
      _ActionItem(
        label: 'Faraid Calculator',
        icon: Icons.calculate,
        route: '/faraid',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),

        // --- THIS IS THE UPDATED GREETING SECTION ---
        FutureBuilder<Map<String, dynamic>>(
          future: _profileDataFuture,
          builder: (context, snapshot) {
            // Get the data, with defaults if it's still loading
            final String name = snapshot.data?['name'] ?? 'User';
            final String? profilePicUrl = snapshot.data?['profile_pic_url'];

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.green[700]!.withOpacity(0.8),
                    Colors.green[500]!.withOpacity(0.6),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Column for the text
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assalamualaikum,',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          name, // Use the dynamically fetched name
                          style: const TextStyle(
                            fontSize: 24,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'May your day be filled with blessings',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.8),
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // The new CircleAvatar for the profile picture
                  CircleAvatar(
                    radius: 35,
                    backgroundColor: Colors.white.withOpacity(0.3),
                    backgroundImage: profilePicUrl != null ? NetworkImage(profilePicUrl) : null,
                    child: profilePicUrl == null
                        ? const Icon(Icons.person, size: 40, color: Colors.white)
                        : null,
                  ),
                ],
              ),
            );
          },
        ),

        // Quick Actions Title (remains the same)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
        ),

        // Grid View (remains the same)
        LayoutBuilder(
          builder: (context, constraints) {
            // ... (rest of the code is unchanged)
            final crossAxisCount = 2;
            final spacing = 12.0;
            final childAspect = 1.2;

            return GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              padding: const EdgeInsets.all(0),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: spacing,
                mainAxisSpacing: spacing,
                childAspectRatio: childAspect,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final it = items[i];
                return _ActionTile(
                  label: it.label,
                  icon: it.icon,
                  background: tileBg,
                  iconColor: tileIcon,
                  textColor: tileText,
                  onTap: () {
                    context.go(it.route);
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}
// The _ActionItem and _ActionTile classes remain unchanged below this point
class _ActionItem {
  final String label;
  final IconData icon;
  final String route;

  _ActionItem({
    required this.label,
    required this.icon,
    required this.route,
  });
}

/// A private helper widget to display a single action tile.
class _ActionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final Color iconColor;
  final Color textColor;
  final VoidCallback onTap;

  const _ActionTile({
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