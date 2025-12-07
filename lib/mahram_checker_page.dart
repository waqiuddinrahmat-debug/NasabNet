// lib/mahram_checker_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import './app_router.dart'; // To use AppRoutes

class MahramCheckerPage extends StatefulWidget {
  const MahramCheckerPage({super.key});

  @override
  State<MahramCheckerPage> createState() => _MahramCheckerPageState();
}

class _MahramCheckerPageState extends State<MahramCheckerPage> {
  late final Future<QuerySnapshot> _familyMembersFuture;

  @override
  void initState() {
    super.initState();
    _familyMembersFuture = _fetchFamilyMembers();
  }

  Future<QuerySnapshot> _fetchFamilyMembers() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      // This should be handled by router redirects, but as a fallback:
      throw Exception('No authenticated user found.');
    }
    // Fetch all documents from 'family_members' that belong to the current user
    return FirebaseFirestore.instance
        .collection('family_members')
        .where('owner_uid', isEqualTo: currentUser.uid)
        .get();
  }

  void _onPersonSelected(String personId) {
    // For now, we'll just show a confirmation.
    // Later, this will navigate to the tree in mahram mode.
    /*ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Selected person with ID: $personId. Next, we will navigate.")),
    );*/
    // Example of future navigation:
    context.push('${AppRoutes.tree}?mahramCheckPersonId=$personId');
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mahram Checker'),
      ),
      body: FutureBuilder<QuerySnapshot>(
        future: _familyMembersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No family members found.'));
          }

          final members = snapshot.data!.docs;

          return ListView.builder(
            itemCount: members.length,
            itemBuilder: (context, index) {
              final personDoc = members[index];
              final personData = personDoc.data() as Map<String, dynamic>;
              final personName = personData['name'] ?? 'Unnamed Person';

              return ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(personName),
                //subtitle: Text('ID: ${personDoc.id}'),
                onTap: () => _onPersonSelected(personDoc.id),
              );
            },
          );
        },
      ),
    );
  }
}
