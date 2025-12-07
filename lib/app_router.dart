// lib/app_router.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import './main.dart'; // Assuming MyHomePage is in main.dart for the '/' route
import './FamilyTreePage.dart'; // Assuming FamilyTreePage.dart is in lib/
import './scaffold_with_nav_bar.dart';
import './login_page.dart';
import './auth_service.dart';
import './signup_page.dart';
import './profile_page.dart';
import './search_page.dart';
import './person_detail_page.dart';
import './mahram_checker_page.dart';
import './wali_finder_page.dart';
import './faraid_calculator_page.dart';
import './lock_screen.dart';
import './admin_dashboard_page.dart';
import './user_management_page.dart';
import './admin_tree_analytics_page.dart';
import './admin_app_analytics_page.dart';
import './system_settings_page.dart';
import 'package:flutter/foundation.dart';

// It's good practice to define route paths as constants
// to avoid typos and make them easily accessible.
class AppRoutes {
  static const String admin = '/admin';
  static const String adminUsers = '/admin/users';
  static const String adminTreeAnalytics = '/admin/trees';
  static const String adminAppAnalytics = '/admin/analytics';
  static const String adminSettings = '/admin/settings';
  static const String lock = '/lock';
  static const String home = '/';
  static const String tree = '/tree';
  static const String wali = '/wali';
  static const String mahram = '/mahram';
  static const String faraid = '/faraid';
  static const String search = '/search';
  static const String profile = '/profile';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String person = '/person';

// Add other route paths here
}
final AuthService authService = AuthService();
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GoRouter router = GoRouter(
  navigatorKey: _rootNavigatorKey,
  refreshListenable: authService,

  // Optional: Add observers for logging or other purposes
  // observers: [GoRouterObserver()], // You'd need to create this class
    // --- REDIRECT LOGIC ---
redirect: (BuildContext context, GoRouterState state) async{
final bool loggedIn = authService.isLoggedIn;
final bool isBiometricSet = isBiometricLockEnabled;
final String location = state.uri.toString();
final bool isGoingToLockScreen = location == AppRoutes.lock;

if (isBiometricSet && loggedIn && !isGoingToLockScreen && !isAppUnlocked) {
  return AppRoutes.lock;
}
final settingsDoc = await FirebaseFirestore.instance.collection('app_settings').doc('global').get();
final bool maintenanceEnabled = (settingsDoc.data() as Map<String, dynamic>?)?['maintenance_enabled'] ?? false;
// Is the user trying to go to the login or signup page?
final bool isGoingToLogin = location == AppRoutes.login;
final bool isGoingToSignup = location == AppRoutes.signup;

// If the user is NOT logged in and is NOT trying to go to login/signup,
// redirect them to the login page.
  if (!loggedIn) {
    // If not logged in, only allow access to login, signup, or lock screen.
    if (!isGoingToLogin && !isGoingToSignup && !isGoingToLockScreen) {
      return AppRoutes.login;
    }
    return null; // Allow navigation to login/signup/lock
  }

  if (loggedIn) {
    // Check the user's role with the retry mechanism
    final user = authService.currentUser;
    String? role;
    if (user != null) {
      for (int i = 0; i < 5; i++) { // Increased retries slightly for safety
        try {
          final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
          if (userDoc.exists && userDoc.data()?.containsKey('role') == true) {
            role = userDoc.data()!['role'];
            break; // Role found, exit loop
          }
        } catch (e) {
          print("Router redirect (attempt ${i + 1}): Could not fetch user role.");
        }
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }
    if (maintenanceEnabled && role != 'admin') {
      // If maintenance is on and user is not an admin, block them.
      // We can show a simple error page or a dedicated maintenance page.
      // For now, let's block login and show a message on the login page itself.
      if (!loggedIn) {
        // If they are not logged in, force them to the login page with a query parameter.
        return '${AppRoutes.login}?maintenance=true';
      }
      // If they are already logged in (e.g., from a previous session), sign them out.
      await authService.signOut();
      return '${AppRoutes.login}?maintenance=true';
    }

    // --- START OF FIX: RESTRUCTURED LOGIC ---

    // 3a. If the user is an admin, their destination is ALWAYS the admin dashboard.
    // This check now takes precedence over all other logged-in checks.
    if (role == 'admin') {
      // If they are an admin but are trying to go anywhere else, send them to the admin page.
      if (!location.startsWith(AppRoutes.admin)) {
        return AppRoutes.admin;
      }
      // If they are already going to the admin page, do nothing.
      return null;
    }

    // 3b. If a non-admin tries to access the admin page, send them home.
    if (role != 'admin' && location.startsWith(AppRoutes.admin)) {
      return AppRoutes.home;
    }

    // 3c. If a logged-in user (of any role) is trying to access login/signup, send them home.
    if (isGoingToLogin || isGoingToSignup) {
      return AppRoutes.home;
    }

    // --- END OF FIX ---
  }

  // 4. If none of the above conditions apply, no redirect is needed.
  return null;
},

errorBuilder: (context, state) => Scaffold( // Basic error page
    appBar: AppBar(title: const Text('Page Not Found')),
    body: Center(
      child: Text('Error: ${state.error?.message ?? 'Unknown error'}'),
    ),
  ),

  routes: <RouteBase>[
    GoRoute(
      path: AppRoutes.admin, // The parent path: '/admin'
      builder: (context, state) => const AdminDashboardPage(),
      // Define sub-routes that build on top of '/admin'
      routes: [
        GoRoute(
          // This path is now relative to the parent, so just 'users'
          path: 'users',
          // The full path will be automatically resolved to '/admin/users'
          builder: (context, state) => const UserManagementPage(),
        ),
        GoRoute(
          path: 'trees', // Will resolve to '/admin/trees'
          builder: (context, state) => const TreeAnalyticsPage(),
        ),
        GoRoute(
          path: 'analytics', // Will resolve to '/admin/analytics'
          builder: (context, state) => const AppAnalyticsPage(),
        ),
        GoRoute(
          path: 'settings', // will resolve to /admin/settings
          builder: (context, state) => const SystemSettingsPage(),
        ),
        // You can add more admin sub-routes here in the future, e.g., 'settings'
      ],
    ),

    GoRoute(
      path: AppRoutes.login,
      builder: (BuildContext context, GoRouterState state) {
        return const LoginPage();
      },
    ),
      GoRoute(
        path: AppRoutes.signup,
        builder: (BuildContext context, GoRouterState state) {
          // We will create SignupPage later
          return const SignupPage();
        },
      ),
    GoRoute( // ADD THIS ENTIRE BLOCK
      path: AppRoutes.lock,
      builder: (context, state) {
        return const LockScreen();
      },
    ),
    GoRoute(
      path: '${AppRoutes.person}/:personId', // Use a parameter for the ID
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        // Extract the personId from the route path
        final personId = state.pathParameters['personId']!;
        return PersonDetailPage(personId: personId);
      },
    ),

    ShellRoute(
      builder: (BuildContext context, GoRouterState state, Widget child) {
        // This builder returns our shell, passing the 'child' page into it
        return ScaffoldWithNavBar(child: child);
      },
      routes: <RouteBase>[
        // These routes are children of the ShellRoute.
        // They will be displayed within the ScaffoldWithNavBar.
        GoRoute(
          path: AppRoutes.home,
          builder: (BuildContext context, GoRouterState state) {
            // This should be your main home screen widget.
            // The content for the home tab
            // If HomeQuickActions is part of MyHomePage, this is correct.
            return const MyHomePageContent(); // Defined in main.dart
          },
        ),
        GoRoute(
          path: AppRoutes.search,
          builder: (context, state) => const SearchPage(),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (context, state) => const ProfilePage(),
        ),
      GoRoute(
       path: AppRoutes.tree,
       builder: (BuildContext context, GoRouterState state) {
         final mahramCheckPersonId = state.uri.queryParameters['mahramCheckPersonId'];
         final waliCheckPersonId = state.uri.queryParameters['waliCheckPersonId']; // <-- ADD THIS
          return FamilyTreePage(
            mahramCheckPersonId: mahramCheckPersonId,
            waliCheckPersonId: waliCheckPersonId,
          );
          },
        // You can also add a name to your route for easier navigation by name
       // name: AppRoutes.tree,
     ),
        GoRoute(
          path: AppRoutes.wali,
          builder: (BuildContext context, GoRouterState state) {
            // This page should also NOT build its own Scaffold, just its content
            return const WaliFinderPage();
          },
        ),
        GoRoute(
          path: AppRoutes.mahram,
          builder: (BuildContext context, GoRouterState state) {
            return const MahramCheckerPage();
          },
        ),
        GoRoute(
          path: AppRoutes.faraid,
          builder: (BuildContext context, GoRouterState state) {
            return const FaraidCalculatorPage();
          },
        ),


      ],
    ),// Add other routes here
  ],
);

// If you need to access GoRouter instance without BuildContext (less common, use with caution)
// you can assign it to a static variable or use a service locator.
// For most cases, `GoRouter.of(context)` or `context.go()` is preferred.

