
// lib/faraid_calculator_page.dartimport 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class Heir {
  final String id;
  final String name;
  final String gender;
  // Add other relevant properties like 'relation' if needed later
  Heir({required this.id, required this.name, required this.gender});
}

/// Represents the final result for a single heir.
class InheritanceShare {
  final String heirName;
  final String shareFraction;
  final String reason;
  final double shareAmount;

  InheritanceShare({
    required this.heirName,
    required this.shareFraction,
    required this.reason,
    this.shareAmount = 0.0,
  });
}

class FaraidCalculatorPage extends StatefulWidget {
  const FaraidCalculatorPage({super.key});

  @override
  State<FaraidCalculatorPage> createState() => _FaraidCalculatorPageState();
}

class _FaraidCalculatorPageState extends State<FaraidCalculatorPage> {
  late final Future<QuerySnapshot> _familyMembersFuture;
  String? _selectedPersonId;
  final _amountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _familyMembersFuture = _fetchFamilyMembers();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<QuerySnapshot> _fetchFamilyMembers() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception('No authenticated user found.');
    }
    return FirebaseFirestore.instance
        .collection('family_members')
        .where('owner_uid', isEqualTo: currentUser.uid)
        .get();
  }

  // --- 2. MODIFY THIS METHOD TO UPDATE STATE ---
  void _onPersonSelected(String personId, List<DocumentSnapshot> allMembers) {
    setState(() {
      if (_selectedPersonId == personId) {
        _selectedPersonId = null; // Deselect if tapped again
      } else {
        _selectedPersonId = personId;
        // When a new person is selected, immediately show the results.
        // We add a small delay to allow the UI to update the selected tile color first.
        Future.delayed(const Duration(milliseconds: 100), () {
          _showResultsSheet(allMembers);
        });
      }
    });
  }

  Future<List<InheritanceShare>> _calculateFaraid(List<DocumentSnapshot> allMembers) async {
    if (_selectedPersonId == null) return [];

    // Find the document for the deceased person
    final deceasedDoc = allMembers.firstWhere((p) => p.id == _selectedPersonId);
    final double totalAmount = double.tryParse(_amountController.text) ?? 0.0;
    // Create an instance of our logic class
    final calculator = FaraidLogic(
      deceased: deceasedDoc,
      allFamilyMembers: allMembers,
      totalAmount: totalAmount,
    );

    // Run the calculation and return the results
    return calculator.calculateShares();
  }

  void _showResultsSheet(List<DocumentSnapshot> allMembers) {
    // Get the name of the deceased person for the title
    final deceasedName = allMembers
        .firstWhere((p) => p.id == _selectedPersonId)
        .get('name');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Allows the sheet to be taller
      builder: (ctx) {
        // Use a fraction of the screen height for a good default size
        return DraggableScrollableSheet(
          expand: false, // Prevents it from taking the full screen initially
          initialChildSize: 0.6, // Start at 60% of screen height
          minChildSize: 0.4,     // Can be dragged down to 40%
          maxChildSize: 0.9,     // Can be dragged up to 90%
          builder: (_, scrollController) {
            return Container(
              padding: const EdgeInsets.only(top: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Sheet Header ---
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text(
                      'Inheritance for $deceasedName',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const Divider(height: 24),

                  // --- Results List ---
                  Expanded(
                    child: FutureBuilder<List<InheritanceShare>>(
                      future: _calculateFaraid(allMembers),
                      builder: (context, calcSnapshot) {
                        if (calcSnapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (calcSnapshot.hasError) {
                          return Center(child: Text("Calculation Error: ${calcSnapshot.error}"));
                        }
                        if (!calcSnapshot.hasData || calcSnapshot.data!.isEmpty) {
                          return const Center(child: Text("No heirs found or calculation failed."));
                        }

                        final shares = calcSnapshot.data!;
                        final currencyFormatter = NumberFormat.currency(locale: 'en_US', symbol: '\$');

                        return ListView.separated(
                          controller: scrollController, // Link to the sheet's scroll controller
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          itemCount: shares.length,
                          separatorBuilder: (context, index) => const Divider(),
                          itemBuilder: (context, index) {
                            final share = shares[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(share.heirName, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(share.reason),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(share.shareFraction, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                  if (share.shareAmount > 0)
                                    Text(
                                      currencyFormatter.format(share.shareAmount),
                                      style: const TextStyle(fontSize: 14, color: Colors.green),
                                    ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Faraid Calculator'),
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

        return SingleChildScrollView(
          child: Column(
            children: [
              // --- NEW: AMOUNT INPUT SECTION ---
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextFormField(
                  controller: _amountController,
                  decoration: const InputDecoration(
                    labelText: 'Total Inheritance Amount (Optional)',
                    prefixText: '\$ ',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  // We call setState to trigger a recalculation when the user changes the amount
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Select the person who has passed away from the list below:',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),

              // --- List of people to select from ---
              ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: members.length,
                  itemBuilder: (context, index) {
                    final personDoc = members[index];
                    final personData = personDoc.data() as Map<String, dynamic>;
                    final personName = personData['name'] ?? 'Unnamed Person';
                    final isSelected = personDoc.id == _selectedPersonId;

                    return ListTile(
                      leading: Icon(
                        Icons.person_remove_outlined,
                        color: isSelected ? Colors.white : null,
                      ),
                      title: Text(
                        personName,
                        style: TextStyle(color: isSelected ? Colors.white : null),
                      ),
                      tileColor: isSelected ? Colors.blue.shade800 : null,
                      onTap: () => _onPersonSelected(personDoc.id, members),
                    );
                  },
                ),
            ],
          )
        );
        },
      ),
    );
  }
}

// ##################################################################
// #                  FARAID CALCULATION LOGIC                      #
// ##################################################################

class FaraidLogic {
  final DocumentSnapshot deceased;
  final List<DocumentSnapshot> allFamilyMembers;
  final double totalAmount;

  FaraidLogic({required this.deceased, required this.allFamilyMembers,required this.totalAmount});

  double _fractionToDouble(String fraction) {
    if (fraction.contains('/')) {
      final parts = fraction.split('/');
      return double.parse(parts[0]) / double.parse(parts[1]);
    }
    // Handle cases like "'Asabah" where there is no fixed fraction
    return 0.0;
  }

  List<InheritanceShare> calculateShares() {
    final List<InheritanceShare> results = [];
    final deceasedData = deceased.data() as Map<String, dynamic>;
    final deceasedGender = deceasedData['gender'];

    // --- 1. Identify Key Heirs ---

    // Find Spouses
    final List<DocumentSnapshot> spouses = allFamilyMembers.where((p) {
      final pData = p.data() as Map<String, dynamic>;
      // A is B's spouse if B is A's spouse or vice-versa
      return pData['spouse_id'] == deceased.id || deceasedData['spouse_id'] == p.id;
    }).toList();

    // Find Parents
    final DocumentSnapshot? father = deceasedData['father_id'] == null ? null : allFamilyMembers.firstWhere((p) => p.id == deceasedData['father_id']);
    final DocumentSnapshot? mother = deceasedData['mother_id'] == null ? null : allFamilyMembers.firstWhere((p) => p.id == deceasedData['mother_id']);

    // Find Children
    final List<DocumentSnapshot> children = allFamilyMembers.where((p) {
      final pData = p.data() as Map<String, dynamic>;
      return pData['father_id'] == deceased.id || pData['mother_id'] == deceased.id;
    }).toList();
    final bool hasSon = children.any((c) => (c.data() as Map<String,dynamic>)['gender'] == 'Male');

    // --- 2. Apply Basic Faraid Rules (Simplified for now) ---

    // Rule for Spouse (Wife)
    if (deceasedGender == 'Male' && spouses.isNotEmpty) {
      final share = children.isEmpty ? "1/4" : "1/8";
      for (var spouse in spouses) {
        results.add(InheritanceShare(
          heirName: (spouse.data() as Map<String, dynamic>)['name'],
          shareFraction: share,
          reason: "Spouse (Wife)",
          shareAmount: totalAmount * _fractionToDouble(share),
        ));
      }
    }

    // Rule for Spouse (Husband)
    if (deceasedGender == 'Female' && spouses.isNotEmpty) {
      final share = children.isEmpty ? "1/2" : "1/4";
      results.add(InheritanceShare(
        heirName: (spouses.first.data() as Map<String, dynamic>)['name'],
        shareFraction: share,
        reason: "Spouse (Husband)",
        shareAmount: totalAmount * _fractionToDouble(share),
      ));
    }

    // Rule for Father
    if (father != null) {
      final share = "1/6";
      results.add(InheritanceShare(
        heirName: (father.data() as Map<String, dynamic>)['name'],
        shareFraction: share, // Simplified - can also be 'Asabah
        reason: "Father",
        shareAmount: totalAmount * _fractionToDouble(share),
      ));
    }

    // Rule for Mother
    if (mother != null) {
      final share = children.isNotEmpty ? "1/6" : "1/3";
      results.add(InheritanceShare(
        heirName: (mother.data() as Map<String, dynamic>)['name'],
        shareFraction: share,
        reason: "Mother",
        shareAmount: totalAmount * _fractionToDouble(share),
      ));
    }

    // Rule for Children
    if (children.isNotEmpty) {
      // This is a placeholder. Real 'Asabah (residue) logic is complex.
      for (var child in children) {
        results.add(InheritanceShare(
          heirName: (child.data() as Map<String, dynamic>)['name'],
          shareFraction: "'Asabah (Residue)",
          reason: "Son/Daughter",
        ));
      }
    }

    if (results.isEmpty) {
      results.add(InheritanceShare(heirName: "No primary heirs found", shareFraction: "-", reason: "Could not find spouse, parents, or children."));
    }

    return results;
  }
}