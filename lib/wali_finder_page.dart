// lib/wali_finder_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import './app_router.dart'; // To use AppRoutes

class WaliFinderPage extends StatefulWidget {
  const WaliFinderPage({super.key});

  @override
  State<WaliFinderPage> createState() => _WaliFinderPageState();
}

class _WaliFinderPageState extends State<WaliFinderPage> {
  late final Future<QuerySnapshot> _femaleMembersFuture;

  @override
  void initState() {
    super.initState();
    _femaleMembersFuture = _fetchFemaleFamilyMembers();
  }

  Future<QuerySnapshot> _fetchFemaleFamilyMembers() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception('No authenticated user found.');
    }
    // Fetch all 'family_members' belonging to the user who are female
    return FirebaseFirestore.instance
        .collection('family_members')
        .where('owner_uid', isEqualTo: currentUser.uid)
        .where('gender', isEqualTo: 'Female') // <-- The key difference
        .get();
  }

  void _onPersonSelected(String personId) {
    // For now, we'll just show a confirmation.
    // Later, this will navigate to the tree in Wali Mode.
    context.push('${AppRoutes.tree}?waliCheckPersonId=$personId');

    // Future navigation will look like this:
    // context.push('${AppRoutes.tree}?waliCheckPersonId=$personId');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wali Finder'),
      ),
      body: FutureBuilder<QuerySnapshot>(
        future: _femaleMembersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'No female members found in the family tree. Add female members with their gender specified to use this feature.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final members = snapshot.data!.docs;

          return ListView.builder(
            itemCount: members.length,
            itemBuilder: (context, index) {
              final personDoc = members[index];
              final personData = personDoc.data() as Map<String, dynamic>;
              final personName = personData['name'] ?? 'Unnamed Person';

              return ListTile(
                leading: const Icon(Icons.woman_2_outlined),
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
