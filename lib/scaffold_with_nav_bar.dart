// lib/scaffold_with_nav_bar.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import './app_router.dart'; // Import to use AppRoutes

class ScaffoldWithNavBar extends StatelessWidget {
  /// The widget to display in the body of the Scaffold.
  /// In our case, this will be the page content from GoRouter.
  final Widget child;

  const ScaffoldWithNavBar({
    super.key,
    required this.child,
  });

  // Helper method to determine the current index of the BottomNavigationBar
  int _calculateSelectedIndex(BuildContext context) {
    // Get the current location from the GoRouter state
    final String location = GoRouterState
        .of(context)
        .uri
        .toString();
    if (location.startsWith(AppRoutes.search)) {
      return 1;
    }
    if (location.startsWith(AppRoutes.profile)) {
      return 2;
    }
    // If none of the above match, we're on the home page
    return 0;
  }

  // Helper method to navigate when a bottom nav item is tapped
  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go(AppRoutes.home);
        break;
      case 1:
        context.go(AppRoutes.search);
        break;
      case 2:
        context.go(AppRoutes.profile);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // We can have a persistent AppBar here if we want one on all pages
      appBar: AppBar(
        title: Text('NasabNet'),
        foregroundColor: Colors.white,
        backgroundColor: Colors.green,
      ),
      body: child, // The page content is displayed here
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Search',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
        currentIndex: _calculateSelectedIndex(context),
        // Highlights the correct tab
        selectedItemColor: Colors.green,
        onTap: (index) => _onItemTapped(index, context), // Navigates on tap
      ),
      // You can also include your Drawer, FloatingActionButton, etc., here
      // if you want them to be on every page within this shell.
    );
  }
}
