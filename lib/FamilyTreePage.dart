// lib/FamilyTreePage.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

// A placeholder for the actual tree UI we will build later
import './family_tree_view.dart';
// A placeholder for the form to create the tree
import './create_tree_form.dart';
import './add_person_form.dart';
import './mahram_checker_page.dart';

enum TreeMode {
  viewing,selectingParent,
  selectingPartner,
  selectingChild,
}

class FamilyTreePage extends StatefulWidget {
  final String? mahramCheckPersonId;
  final String? waliCheckPersonId;
  const FamilyTreePage({
    super.key,
    this.mahramCheckPersonId,
    this.waliCheckPersonId,
  });

  @override
  State<FamilyTreePage> createState() => _FamilyTreePageState();
}

class _FamilyTreePageState extends State<FamilyTreePage> {
  String getAppBarTitle() {
    if (widget.mahramCheckPersonId != null) return 'Mahram Checker';
    if (widget.waliCheckPersonId != null) return 'Wali Finder'; // <-- ADD THIS
    return 'Family Tree';
  }

  bool isInCheckMode() {
    return widget.mahramCheckPersonId != null || widget.waliCheckPersonId != null; // <-- ADD THIS
  }
  // We use a Stream to listen for real-time updates to the user's data
  late final Stream<DocumentSnapshot> _userStream;
  bool _isCreatingTree = false;
  final GlobalKey<FamilyTreeViewState> _treeViewKey = GlobalKey<FamilyTreeViewState>();  TreeMode _currentMode = TreeMode.viewing;
  @override
  void initState() {
    super.initState();
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      // This case is handled by the router, but as a fallback:
      // We create a stream that will emit an error.
      _userStream = Stream.error("User not logged in.");
      return;
    }

    // This is the crucial change. We now fetch the user's document
    // to decide which tree data to show.
    _userStream = FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid)
        .snapshots();
  }


  void _startCreatingTree() {
    setState(() {
      _isCreatingTree = true;
    });
  }

  // This will be called from the form when the tree is saved
  void _onTreeCreated() {
    setState(() {
      _isCreatingTree = false;
    });
  }
  void _showAddPersonMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add a New Person',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Select the relationship to add:',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              // Use ListTile for clean, tappable rows
              ListTile(
                leading: const Icon(Icons.arrow_upward),
                title: const Text('Add Parent (Ascending)'),
                subtitle: const Text('Add a father or mother to an existing person.'),
                onTap: () {
                  Navigator.of(ctx).pop(); // Close the bottom sheet
                  setState(() {
                    _currentMode = TreeMode.selectingParent;
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_forward),
                title: const Text('Add Partner(Linear)'),
                subtitle: const Text('Add a husband or wife to an existing person.'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _currentMode = TreeMode.selectingPartner;
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_downward),
                title: const Text('Add Child (Descending)'),
                subtitle: const Text('Add a son or daughter to an existing person.'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _currentMode = TreeMode.selectingChild;
                  });
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _cancelSelectionMode() {
    setState(() {
      _currentMode = TreeMode.viewing;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(getAppBarTitle()),
        //title: Text(widget.mahramCheckPersonId != null ? 'Mahram Checker' : 'Family Tree'),
        leading: _currentMode != TreeMode.viewing
            ? IconButton(
          icon: const Icon(Icons.close),
          onPressed: _cancelSelectionMode,
          tooltip: 'Cancel Selection',
        )
            : null,
      ),
      // In C:/NasabNet/lib/FamilyTreePage.dart

      floatingActionButton:
      // Don't show any FAB if we are in a special check mode or not viewing
      isInCheckMode() || _currentMode != TreeMode.viewing ? null :
      StreamBuilder<DocumentSnapshot>(
        stream: _userStream,
        builder: (context, snapshot) {
          // 1. Add more robust checks before accessing data
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const SizedBox.shrink();
          }

          // 2. Safely get user data and role
          final userData = snapshot.data!.data() as Map<String, dynamic>?; // Make it nullable
          final String userRole = userData?['role'] ?? 'user';
          final bool hasFamilyTree = userData?['hasFamilyTree'] ?? false;

          // 3. If role is 'user' or there's no tree, show nothing.
          if (userRole == 'user' || !hasFamilyTree || _isCreatingTree) {
            return const SizedBox.shrink();
          }

          // 4. If all checks pass, show the button (for editor/developer)
          return FloatingActionButton(
            onPressed: () => _showAddPersonMenu(context),
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
            child: const Icon(Icons.add),
            tooltip: 'Add Person',
          );
        },
      ),


      // StreamBuilder will rebuild its child whenever new data arrives from the stream
      body: StreamBuilder<DocumentSnapshot>(
        stream: _userStream,
        builder: (context, snapshot) {
          // 1. Show a loading spinner while we're waiting for data
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // 2. Handle any errors
          if (snapshot.hasError) {
            return const Center(child: Text('Something went wrong.'));
          }

          // 3. If there's no data, something is wrong with the user document
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('User data could not be found.'));
          }

          // At this point, we have the user's document data
          final userData = snapshot.data!.data() as Map<String, dynamic>;

          // 4. CHECK IF THE FAMILY TREE EXISTS. We'll use a field 'hasFamilyTree'.
          final bool hasFamilyTree = userData['hasFamilyTree'] ?? false;

          // If user is currently in the process of creating the tree, show the form.
          if (_isCreatingTree) {
            return CreateTreeForm(onTreeCreated: _onTreeCreated);
          }

          // 5. DECIDE WHAT TO DISPLAY BASED ON YOUR LOGIC
          if (hasFamilyTree) {
            // If the tree exists, show the FamilyTreeView widget
            return FamilyTreeView(
              key: _treeViewKey,
              mode: _currentMode,
              mahramCheckPersonId: widget.mahramCheckPersonId,
              waliCheckPersonId: widget.waliCheckPersonId,
              onPersonSelected: (personId, personName) {
                if (isInCheckMode()) {
                  // This is for Mahram/Wali/Faraid selections
                  context.pop({'personId': personId, 'personName': personName});
                  return;
                }

                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true, // Important for keyboard to not cover the sheet
                  builder: (ctx) {
                    return AddPersonForm(
                      mode: _currentMode,
                      selectedPersonId: personId,
                      selectedPersonName: personName,
                      onSave: () async {
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
                        await _treeViewKey.currentState?.refreshTree();
                        if (mounted) {
                          setState(() {
                            _currentMode = TreeMode.viewing;
                          });
                        }
                      }
                    );

              },
            ).
                whenComplete(() {
                  setState(() {
                    _currentMode = TreeMode.viewing;
                  });
                });
                // We no longer need to manually set the state here.
              },
            );
          } else {
            // If the tree does NOT exist, show the "Start" button
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_circle_outline, size: 80, color: Colors.grey),
                  const SizedBox(height: 20),
                  const Text(
                    'No family tree found.',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Get started by adding your information.',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: _startCreatingTree,
                    icon: const Icon(Icons.add),
                    label: const Text('Start Your Family Tree!'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                      textStyle: const TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }
}




// lib/features/family_tree/family_tree_page.dart (or your preferred path)
/*import 'package:flutter/material.dart';
import './app_router.dart';

class FamilyTreePage extends StatelessWidget {
  const FamilyTreePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Family Tree'),
        // backgroundColor: Theme.of(context).colorScheme.primary, // Optional: match theme
        // foregroundColor: Theme.of(context).colorScheme.onPrimary, // Optional
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.account_tree_outlined, size: 100, color: Colors.blueGrey),
            const SizedBox(height: 20),
            const Text(
              'Welcome to the Family Tree!',
              style: TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 10),
            const Text('Here you can view and manage your family tree.'),
            // TODO: Add your Family Tree UI and logic here
          ],
        ),
      ),
    );
  }
}*/