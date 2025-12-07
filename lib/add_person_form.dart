// lib/add_person_form.dart
import 'package:flutter/material.dart';import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import './FamilyTreePage.dart'; // For the TreeMode enum

class AddPersonForm extends StatefulWidget {
  final TreeMode mode;
  final String selectedPersonId;
  final String selectedPersonName;
  final VoidCallback onSave;

  const AddPersonForm({
    super.key,
    required this.mode,
    required this.selectedPersonId,
    required this.selectedPersonName,
    required this.onSave,
  });

  @override
  State<AddPersonForm> createState() => _AddPersonFormState();
}

class _AddPersonFormState extends State<AddPersonForm> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _dobController = TextEditingController();
  String? _gender; // To store selected gender

  @override
  void initState() {
    super.initState();
    if (widget.mode == TreeMode.selectingPartner) {
      _determinePartnerGender();
    }
  }

  Future<void> _determinePartnerGender() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('family_members')
          .doc(widget.selectedPersonId)
          .get();
      final selectedPersonGender = doc.data()?['gender'];

      if (mounted) {
        setState(() {
          // Set the gender to the opposite of the selected person
          if (selectedPersonGender == 'Male') {
            _gender = 'Female';
          } else if (selectedPersonGender == 'Female') {
            _gender = 'Male';
          }
        });
      }
    } catch (e) {
      print("Could not determine partner gender: $e");
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  String _getRelationshipType() {
    switch (widget.mode) {
      case TreeMode.selectingParent:
        return _gender == 'Male' ? 'father_id' : 'mother_id';
      case TreeMode.selectingChild:
        return 'children'; // We will handle this as an array
      case TreeMode.selectingPartner:
        return 'spouse_id'; // For now, we'll implement spouse first
      default:
        return '';
    }
  }

  // In lib/add_person_form.dart

  Future<void> _saveNewPerson() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (widget.mode != TreeMode.selectingPartner && _gender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a gender.')),
      );
      return;
    }

    setState(() { _isLoading = true; });

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      setState(() { _isLoading = false; });
      return;
    }

    final db = FirebaseFirestore.instance;
    final batch = db.batch();

    try {
      final newPersonRef = db.collection('family_members').doc();
      final selectedPersonRef = db.collection('family_members').doc(widget.selectedPersonId);
      final relationshipType = _getRelationshipType();

      // --- LOGIC FOR ADDING A PARENT OR SPOUSE ---
      if (widget.mode == TreeMode.selectingPartner) {
        // Logic for adding a spouse (this part was already correct)
        batch.update(selectedPersonRef, {'spouse_id': newPersonRef.id});
        batch.set(newPersonRef, {
          'name': _nameController.text,
          'dob': _dobController.text,
          'gender': _gender,
          'owner_uid': currentUser.uid,
          'spouse_id': widget.selectedPersonId,
        });

      } else if (widget.mode == TreeMode.selectingParent) {
        // --- NEW, CORRECTED LOGIC FOR ADDING A PARENT ---

        // 1. Get the document of the child to check for an existing parent.
        final childDoc = await selectedPersonRef.get();
        final childData = childDoc.data() as Map<String, dynamic>? ?? {};

        final newParentData = {
          'name': _nameController.text,
          'dob': _dobController.text,
          'gender': _gender,
          'owner_uid': currentUser.uid,
          // 'spouse_id' will be added conditionally below
        };

        // 2. Check if we are adding a father or mother
        if (_gender == 'Male') { // Adding a father
          final otherParentId = childData['mother_id'];
          if (otherParentId != null) {
            // Mother exists, so link them as spouses.
            final motherRef = db.collection('family_members').doc(otherParentId);
            batch.update(motherRef, {'spouse_id': newPersonRef.id}); // Update mother with father's ID
            newParentData['spouse_id'] = otherParentId; // Add mother's ID to father's data
          }
        } else { // Adding a mother
          final otherParentId = childData['father_id'];
          if (otherParentId != null) {
            // Father exists, so link them as spouses.
            final fatherRef = db.collection('family_members').doc(otherParentId);
            batch.update(fatherRef, {'spouse_id': newPersonRef.id}); // Update father with mother's ID
            newParentData['spouse_id'] = otherParentId; // Add father's ID to mother's data
          }
        }

        // 3. Set the new parent's data and update the child document
        batch.set(newPersonRef, newParentData);
        batch.update(selectedPersonRef, {relationshipType: newPersonRef.id});

      } else if (widget.mode == TreeMode.selectingChild) {
        // Logic for adding a child (this part was already correct)
        final parentDoc = await selectedPersonRef.get();
        final parentData = parentDoc.data() as Map<String, dynamic>;
        final parentGender = parentData['gender'];

        // Prepare the data for the new child.
        final newChildData = {
          'name': _nameController.text,
          'dob': _dobController.text,
          'gender': _gender,
          'owner_uid': currentUser.uid,
        };

        // Assign the selected parent's ID to the correct field (father_id or mother_id)
        if (parentGender == 'Male') {
          newChildData['father_id'] = widget.selectedPersonId;
        } else {
          newChildData['mother_id'] = widget.selectedPersonId;
        }

        // Now, intelligently find and assign the OTHER parent, if they exist.
        final otherParentId = parentData['spouse_id'];
        if (otherParentId != null) {
          // If the selected parent has a spouse, link the child to them as well.
          final otherParentRef = db.collection('family_members').doc(
              otherParentId);
          final otherParentDoc = await otherParentRef.get();
          if (otherParentDoc.exists) {
            final otherParentGender = otherParentDoc.data()?['gender'];
            if (otherParentGender == 'Male') {
              newChildData['father_id'] = otherParentId;
            } else {
              newChildData['mother_id'] = otherParentId;
            }
          }
        }

        // Set the final combined data for the new child document.
        batch.set(newPersonRef, newChildData);
      }

        // 3. Commit the changes
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New person added successfully!')),
        );
        //Navigator.of(context).pop(); // Close the form
        widget.onSave(); // Refresh the tree view
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add person: ${e.toString()}')),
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
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.mode == TreeMode.selectingPartner ? 'Add Partner' : 'Add New Person',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              'Relative to: ${widget.selectedPersonName}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Full Name'),
              validator: (v) => v == null || v.isEmpty ? 'Please enter a name' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _dobController,
              decoration: const InputDecoration(labelText: 'Date of Birth'),
              validator: (v) => v == null || v.isEmpty ? 'Please enter a date of birth' : null,
            ),
            const SizedBox(height: 16),
            if (widget.mode != TreeMode.selectingPartner)
              DropdownButtonFormField<String>(
                value: _gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                items: ['Male', 'Female'].map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (newValue) {
                  setState(() {
                    _gender = newValue;
                  });
                },
                validator: (v) => v == null ? 'Please select a gender' : null,
              )
            else if (_gender != null)
            // If adding a partner, just show the determined gender as read-only info
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_gender == 'Male' ? Icons.man : Icons.woman, color: Colors.grey.shade600),
                title: const Text('Gender'),
                subtitle: Text(_gender!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _saveNewPerson,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Person'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
