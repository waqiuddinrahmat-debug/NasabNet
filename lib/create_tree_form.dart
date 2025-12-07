// lib/widgets/create_tree_form.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CreateTreeForm extends StatefulWidget {
  final VoidCallback onTreeCreated;

  const CreateTreeForm({super.key, required this.onTreeCreated});

  @override
  State<CreateTreeForm> createState() => _CreateTreeFormState();
}

class _CreateTreeFormState extends State<CreateTreeForm> {
  // A controller to manage the pages of our form
  final _pageController = PageController();
  // A key to validate all forms
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  int _currentPageIndex = 0;

  // --- Controllers for User's Info ---
  final _userNameController = TextEditingController();
  final _userDobController = TextEditingController(); // DOB = Date of Birth

  // --- Controllers for Father's Info ---
  final _fatherNameController = TextEditingController();
  final _fatherDobController = TextEditingController();

  // --- Controllers for Mother's Info ---
  final _motherNameController = TextEditingController();
  final _motherDobController = TextEditingController();

  @override
  void dispose() {
    _pageController.dispose();
    _userNameController.dispose();
    _userDobController.dispose();
    _fatherNameController.dispose();
    _fatherDobController.dispose();
    _motherNameController.dispose();
    _motherDobController.dispose();
    super.dispose();
  }

  /// --- The Core Logic to Save the Family Tree ---
  Future<void> _saveFamilyTree() async {
    // 1. Validate the form
    if (!_formKey.currentState!.validate()) {
      // If validation fails, find the page with the error and jump to it
      // This is an advanced touch, but good for user experience.
      return;
    }
    final String? userGender = await showDialog<String>(
      context: context,
      barrierDismissible: false, // User must choose
      builder: (context) => AlertDialog(
        title: const Text('Confirm Your Gender'),
        content: const Text('Please select your gender to continue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('Female'),
            child: const Text('Female'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('Male'),
            child: const Text('Male'),
          ),
        ],
      ),
    );

    // If the user cancelled the dialog, do not proceed.
    if (userGender == null) return;
    setState(() { _isLoading = true; });

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      // User is not logged in, can't proceed
      setState(() { _isLoading = false; });
      return;
    }

    // 2. Get references to Firestore
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(currentUser.uid);
    // Create a new collection 'family_members' to store all people
    final membersCollection = db.collection('family_members');

    try {
      // 3. Prepare the data for each person
      final selfData = {
        'name': _userNameController.text,
        'dob': _userDobController.text,
        'gender': userGender,
        'owner_uid': currentUser.uid, // Link this person to the user who created them
      };
      final batch = db.batch();
      final fatherDocRef = membersCollection.doc();
      final motherDocRef = membersCollection.doc();

      final fatherData = {
        'name': _fatherNameController.text,
        'dob': _fatherDobController.text,
        'gender': 'Male',
        'owner_uid': currentUser.uid,
        'spouse_id': motherDocRef.id,
      };

      final motherData = {
        'name': _motherNameController.text,
        'dob': _motherDobController.text,
        'gender': 'Female',
        'owner_uid': currentUser.uid,
        'spouse_id': fatherDocRef.id,
      };

      // 4. Use a batch write to save all data at once. This is safer.
      // If one part fails, the whole operation is cancelled

      // Create documents for father and mother
      batch.set(fatherDocRef, fatherData);
      batch.set(motherDocRef, motherData);

      // Create the document for the user themselves, linking to their parents
      final selfDocRef = membersCollection.doc();
      batch.set(selfDocRef, {
        ...selfData, // include name and dob
        'father_id': fatherDocRef.id, // Link to the father's document ID
        'mother_id': motherDocRef.id, // Link to the mother's document ID
      });

      // 5. Finally, update the main user document
      // Set `hasFamilyTree` to true and store the ID of the user's own node
      batch.update(userRef, {
        'hasFamilyTree': true,
        'self_node_id': selfDocRef.id,
      });

      // 6. Commit the batch write to the database
      await batch.commit();

      // Notify the parent widget that the tree has been created successfully
      widget.onTreeCreated();

    } catch (e) {
      // Handle errors
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save tree: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() { _isLoading = false; });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          // Use Expanded to make the PageView take up available space
          Expanded(
            child: PageView(
              controller: _pageController,
              // Disable swiping between pages to force user to use buttons
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _currentPageIndex = index;
                });
              },

              children: [
                _buildFormPage(
                  title: "About You",
                  subtitle: "Let's start with your information.",
                  icon: Icons.person,
                  fields: [
                    _buildTextField(_userNameController, "Full Name"),
                    _buildTextField(_userDobController, "Date of Birth (e.g., 01 Jan 2000)"),
                  ],
                ),
                _buildFormPage(
                  title: "Your Father",
                  subtitle: "Now, enter your father's details.",
                  icon: Icons.man,
                  fields: [
                    _buildTextField(_fatherNameController, "Father's Full Name"),
                    _buildTextField(_fatherDobController, "Father's Date of Birth"),
                  ],
                ),
                _buildFormPage(
                  title: "Your Mother",
                  subtitle: "Finally, enter your mother's details.",
                  icon: Icons.woman,
                  fields: [
                    _buildTextField(_motherNameController, "Mother's Full Name"),
                    _buildTextField(_motherDobController, "Mother's Date of Birth"),
                  ],
                ),
              ],
            ),
          ),
          // Navigation Buttons
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Back Button
                TextButton(
                  onPressed: () {
                    // Go to the previous page if not on the first page
                    if (_currentPageIndex > 0) {
                      _pageController.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: const Text("Back"),
                ),
                // Next / Save Button
                ElevatedButton(
                  onPressed: _isLoading ? null : () {
                    // If on the last page, save the tree
                    if (_currentPageIndex == 2) {
                      _saveFamilyTree();
                    } else {
                      // Otherwise, go to the next page
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(_currentPageIndex == 2 ? "Save Tree" : "Next"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to build a reusable form page
  Widget _buildFormPage({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> fields,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 48, color: Colors.green),
          const SizedBox(height: 16),
          Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(subtitle, style: TextStyle(fontSize: 16, color: Colors.grey[600])),
          const SizedBox(height: 32),
          ...fields, // Add all the text fields
        ],
      ),
    );
  }

  // Helper method to build a reusable text field
  Widget _buildTextField(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter the $label';
          }
          return null;
        },
      ),
    );
  }
}
