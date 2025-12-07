import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import './HomeQuickAction.dart';
import 'package:shared_preferences/shared_preferences.dart';

import './app_router.dart';

bool isBiometricLockEnabled = false;
bool isAppUnlocked = false;
const String biometricEnabledKey = 'biometric_enabled';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final prefs = await SharedPreferences.getInstance();
  isBiometricLockEnabled = prefs.getBool(biometricEnabledKey) ?? false;
  runApp(MyApp());

}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      title: 'NasabNet',
    );
  }
}
class MyHomePageContent extends StatelessWidget {
  const MyHomePageContent({super.key});

  @override
  Widget build(BuildContext context) {
    // Return ONLY the content for the body of the home page.
    // The Scaffold, AppBar, and BottomNavBar are now in ScaffoldWithNavBar.
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: HomeQuickActions(),
      ),
    );
  }
}


/*
class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => MyHomePageState();
}*/

/*class MyHomePageState extends State<MyHomePage> {
  int _selectedIndex = 0;

  // Method to handle bottom navigation bar item taps
  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });*/
    /*Widget page;
    switch (_selectedIndex) {
      case 0:
        page = GeneratorPage();
        break;
      case 1:
        page = FavoritesPage();
        break;
      default:
        throw UnimplementedError('no widget for $_selectedIndex');
    }*/
    // Handle bottom navigation tap if necessary, possibly using GoRouter
    // For example, to navigate with BottomNavigationBar:
    // switch (index) {
    //   case 0:
    //     context.go(AppRoutes.home); // Assuming '/' is home
    //     break;
    //   case 1:
    //     // context.go(AppRoutes.search); // If you have a search route
    //     break;
    //   // ...
    // }
  //}
/*
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('NasabNet'),
        foregroundColor: Colors.white,
        backgroundColor: Colors.green,
      ),
        return const Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const HomeQuickActions(),
          ),
        );
      /*body: Center(
        //child: PlaceHolder();
          child: Container(
            child: Column(
              children: [
                  Row(
                    children: [
                      Container(
                        child: Text('Hello'),
                      ),
                      Container(
                        child: Text('Hello'),
                      ),
                    ],

                  ),
                Row(
                  children: [
                    Container(
                      child: Text('Hello'),
                    ),
                    Container(
                      child: Text('Hello'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ),*/

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Siot')),
          );
        },
        backgroundColor: Colors.green,
        child: Icon(
          Icons.add,
          color: Colors.white,
        ),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            DrawerHeader(
              decoration: BoxDecoration(
                color: Colors.green,
              ),
              child: Text(
                'NasabNet',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                ),
              ),
            ),
            ListTile(
              title: Text('Home'),
              onTap: () {
                // Handle item 1 tap
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: Text('Profile'),
              onTap: () {
                // Handle item 2 tap
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),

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
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.green,
        onTap: _onItemTapped,
      ),
      persistentFooterButtons: <Widget>[
        TextButton(
          onPressed: () {},
          child: Text('Footer Button 1'),
        ),
        TextButton(
          onPressed: () {},
          child: Text('Footer Button 2'),
        ),
      ],
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false,
      drawerScrimColor: Colors.black.withValues(alpha: 0.5),
    );
  }
}

/*class GeneratorPage extends StatelessWidget {
  const GeneratorPage({super.key});

  @override
  Widget build(BuildContext context) {
    // TODO: implement build
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              ElevatedButton(onPressed: (){Placeholder();}, child: Text('Family Tree')),
            ],
          ),
        ],
      ), // Removed the extra );
    );
  }
}*/


/*
class HomeRoute extends StatelessWidget {
  const HomeRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Geeks for Geeks'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ), // AppBar
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ElevatedButton(
              style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.all(Colors.green),
                  foregroundColor: WidgetStateProperty.all(Colors.white)),
              child: const Text('Click Me!'),
              onPressed: () {
                Navigator.pushNamed(context, '/second');
              },
            ), // ElevatedButton
            ElevatedButton(
              style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.all(Colors.green),
                  foregroundColor: WidgetStateProperty.all(Colors.white)),
              child: const Text('Tap Me!'),
              onPressed: () {
                Navigator.pushNamed(context, '/third');
              },
            ), // ElevatedButton
          ], // <Widget>[]
        ), // Column
      ), // Center
    ); // Scaffold
  }
}

class SecondRoute extends StatelessWidget {
  const SecondRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Click Me Page"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ), // AppBar
      body: Center(
        child: ElevatedButton(
          style: ButtonStyle(
              backgroundColor: WidgetStateProperty.all(Colors.green),
              foregroundColor: WidgetStateProperty.all(Colors.white)),
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Back!'),
        ), // ElevatedButton
      ), // Center
    ); // Scaffold
  }
}

class ThirdRoute extends StatelessWidget {
  const ThirdRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Tap Me Page"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ), // AppBar
    ); // Scaffold
  }
}
*/
*/