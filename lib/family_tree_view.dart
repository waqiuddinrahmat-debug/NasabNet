import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import './FamilyTreePage.dart'; // For TreeMode enum
import './person_model.dart'; // Import the new Person model
import './add_person_form.dart';
import 'package:go_router/go_router.dart';
import './app_router.dart';


enum MahramStatus {
  self,         // The person who is the focus of the check
  mahram,       // A mahram to the focus person
  nonMahram,    // Not a mahram to the focus person
  notApplicable // Not in mahram checking mode
}

// --- Callbacks and Constants ---
typedef PersonSelectedCallback = void Function(String personId, String personName);
const double cardWidth = 150.0;
const double cardHeight = 180.0;
const double horizontalSpacing = 40.0;
const double verticalSpacing = 80.0;

class FamilyTreeView extends StatefulWidget {
  final TreeMode mode;
  final PersonSelectedCallback onPersonSelected;
  final String? mahramCheckPersonId;
  final String? waliCheckPersonId;

  const FamilyTreeView({
    super.key,
    this.mode = TreeMode.viewing,
    required this.onPersonSelected,
    this.mahramCheckPersonId,
    this.waliCheckPersonId,
  });

  @override
  State<FamilyTreeView> createState() => FamilyTreeViewState();
}

// A simple class to hold a person and their calculated position
class PositionedPerson {
  final Person person;
  final Offset position;
  PositionedPerson(this.person, this.position);
}

class FamilyTreeViewState extends State<FamilyTreeView> {
  late Future<Map<String, dynamic>> _treeDataFuture;
  Key _treeKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    _treeDataFuture = _fetchAndBuildTree();
  }

  Future<void> refreshTree() async{
    final completer = Completer<void>();
    setState(() {
      _treeKey = UniqueKey();
      _treeDataFuture = _fetchAndBuildTree();
      _treeDataFuture.whenComplete(() => completer.complete());
    });
    return completer.future;
  }


  Future<Map<String, dynamic>> _fetchAndBuildTree() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) throw Exception("Not logged in!");

    final db = FirebaseFirestore.instance;
    // 1. Get the current user's document first to determine which tree to load.
    final userDoc = await db.collection('users').doc(currentUser.uid).get();
    if (!userDoc.exists) throw Exception("User document not found.");
    final userData = userDoc.data()!;

    // 2. Decide which UID to use for fetching the tree members.
    // If the user's role is 'user', they are a viewer, so use the 'owner_uid' from their document.
    // Otherwise (if they are an 'editor'), they own the tree, so use their own UID.
    final String treeOwnerUid = userData['role'] == 'user'
        ? userData['owner_uid']
        : currentUser.uid;


    final membersSnapshot = await db
        .collection('family_members')
        .where('owner_uid', isEqualTo: treeOwnerUid) // <-- THIS IS THE NEW, CORRECT WAY
        .get();

    // ... the rest of the method remains the same ...
    if (membersSnapshot.docs.isEmpty) {
      // This now correctly handles the case where a user has joined an EMPTY tree.
      // We can return an empty map or handle it gracefully.
      return {
        'rootPerson': null,
        'peopleMap': <String, Person>{},
      };
    }

    final Map<String, Person> peopleMap = {
      for (var doc in membersSnapshot.docs) doc.id: Person.fromFirestore(doc),
    };
    final Map<String, Map<String, dynamic>> rawDataMap = {
      for (var doc in membersSnapshot.docs) doc.id: doc.data() as Map<String, dynamic>,
    };

    // Link all objects together robustly
    for (final personId in peopleMap.keys) {
      final person = peopleMap[personId]!;
      final data = rawDataMap[personId]!;

      // Link parents
      if (data['father_id'] != null) person.father = peopleMap[data['father_id']];
      if (data['mother_id'] != null) person.mother = peopleMap[data['mother_id']];

      // Link spouses (Handles one-way and two-way links from the database)
      if (data['spouse_id'] != null) {
        final spouse = peopleMap[data['spouse_id']];
        if (spouse != null) {
          if (!person.spouses.any((s) => s.id == spouse.id)) person.spouses.add(spouse);
          if (!spouse.spouses.any((s) => s.id == person.id)) spouse.spouses.add(person);
        }
      }

      // Link children
      for (final potentialChildId in peopleMap.keys) {
        final childData = rawDataMap[potentialChildId]!;
        if (childData['father_id'] == personId || childData['mother_id'] == personId) {
          final childObject = peopleMap[potentialChildId]!;
          if (!person.children.any((c) => c.id == childObject.id)) {
            person.children.add(childObject);
          }
        }
      }
    }

    final selfNodeId = userDoc.data()?['self_node_id'];
    Person? rootPerson = peopleMap[selfNodeId] ?? peopleMap.values.first;

    // The layout MUST start from the highest ancestor.
    while (rootPerson!.father != null || rootPerson.mother != null) {
      rootPerson = rootPerson.father ?? rootPerson.mother;
    }

    return {
      'rootPerson': rootPerson,
      'peopleMap': peopleMap,
    };
  }


/*
  // All the data fetching logic remains the same as it's working correctly.
  Future<Person> _fetchTree() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) throw Exception("Not logged in!");

    final db = FirebaseFirestore.instance;
    final userDoc = await db.collection('users').doc(currentUser.uid).get();
    final selfNodeId = userDoc.data()?['self_node_id'];
    if (selfNodeId == null) throw Exception("Family tree not started.");

    return _fetchPersonAndParents(selfNodeId, db, maxDepth: 3);
  }

  Future<Person> _fetchPersonAndParents(String personId, FirebaseFirestore db, {required int maxDepth}) async {
    if (maxDepth < 0) {
      final doc = await db.collection('family_members').doc(personId).get();
      if (!doc.exists) throw Exception("Person with ID $personId not found.");
      return Person.fromFirestore(doc);
    }

    final personDoc = await db.collection('family_members').doc(personId).get();
    if (!personDoc.exists) throw Exception("Person with ID $personId not found.");

    final person = Person.fromFirestore(personDoc);
    final data = personDoc.data() as Map<String, dynamic>;

    if (data['father_id'] != null) {
      person.father = await _fetchPersonAndParents(data['father_id'], db, maxDepth: maxDepth - 1);
    }
    if (data['mother_id'] != null) {
      person.mother = await _fetchPersonAndParents(data['mother_id'], db, maxDepth: maxDepth - 1);
    }

    return person;

  }*/


  @override
  Widget build(BuildContext context) {
    void handlePersonSelected(String personId, String personName) {
      /*showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => AddPersonForm(
          mode: widget.mode,
          selectedPersonId: personId,
          selectedPersonName: personName,
          onSave: _refreshTree,
        ),
      );*/
      widget.onPersonSelected(personId, personName);
    }

    return FutureBuilder<Map<String, dynamic>>(
      key: _treeKey,
      future: _treeDataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}", textAlign: TextAlign.center));
        }
        if (!snapshot.hasData) {
          return const Center(child: Text("No data found."));
        }

        final rootPerson = snapshot.data!['rootPerson'] as Person?;
        if (rootPerson == null) {
          return const Center(child: Text("The owner has not started their family tree yet."));
        }
        final peopleMap = snapshot.data!['peopleMap'] as Map<String, Person>;
        MahramLogic? mahramLogic;

        String? waliId; // This will hold the ID of the father.

        if (widget.waliCheckPersonId != null) {
          final woman = peopleMap[widget.waliCheckPersonId];
          if (woman != null && woman.spouses.isNotEmpty) {
            waliId = woman.spouses.first.id;
          }
        }

        if (widget.mahramCheckPersonId != null) {
          final focusPerson = peopleMap[widget.mahramCheckPersonId];
          if (focusPerson != null) {
            mahramLogic = MahramLogic(focusPerson: focusPerson, allPeople: peopleMap);
          }
        }
        // --- NEW, CORRECTED LAYOUT LOGIC ---
        final layoutResult = _calculateLayout(rootPerson);
        final positionedPeople = layoutResult['people'] as List<PositionedPerson>;
        final Size treeSize = layoutResult['size'] as Size;

        return LayoutBuilder(
            builder: (context, constraints) {
              // Determine the final canvas size to be at least as big as the screen
              final canvasWidth = treeSize.width > constraints.maxWidth ? treeSize.width : constraints.maxWidth;
              final canvasHeight = treeSize.height > constraints.maxHeight ? treeSize.height : constraints.maxHeight;

              // Calculate the offset to center the tree on the canvas
              final initialOffset = Offset(
                (canvasWidth - treeSize.width) / 2,
                canvasHeight - treeSize.height, // Align the root (bottom) to the canvas bottom
              );

              return InteractiveViewer(
                constrained: false, // Allow panning outside screen bounds
                child: SizedBox(
                  width: canvasWidth,
                  height: canvasHeight,
                  child: Stack(
                    children: [
                      // --- Build Lines ---
                      ..._buildLines(positionedPeople, initialOffset),
                      // --- Build Cards ---
                      ..._buildCards(positionedPeople, handlePersonSelected, initialOffset, mahramLogic, waliId),
                    ],
                  ),
                ),
              );
            }
        );
      },
    );
  }

  // --- REWRITTEN: Layout Calculation Logic ---
// In C:/NasabNet/lib/family_tree_view.dart

  // --- REWRITTEN & CORRECTED: Layout Calculation Logic ---
  Map<String, dynamic> _calculateLayout(Person root) {
    final Map<String, PositionedPerson> positionedPeople = {};
    final Map<String, int> levels = {};
    final Map<int, List<Person>> nodesByLevel = {};
    final Map<String, double> xOffsets = {};

    // 1. Traverse the tree NON-RECURSIVELY to assign a generation 'level' to every person.
    final List<Person> queue = [root];
    final Set<String> visited = {root.id};
    levels[root.id] = 0;
    int minLevel = 0;
    int maxLevel = 0;

    int head = 0;
    while(head < queue.length) {
      final person = queue[head++];
      final level = levels[person.id]!;

      if (level < minLevel) minLevel = level;
      if (level > maxLevel) maxLevel = level;

      final relatives = [...person.parents, ...person.spouses, ...person.children];
      for (final relative in relatives) {
        if (relative != null && !visited.contains(relative.id)) {
          visited.add(relative.id);
          int relativeLevel = level;
          if (person.parents.contains(relative)) {
            relativeLevel = level - 1;
          } else if (person.children.contains(relative)) {
            relativeLevel = level + 1;
          }
          levels[relative.id] = relativeLevel;
          queue.add(relative);
        }
      }
    }

    // Add all visited people to their respective level group
    for (final person in queue) {
      final level = levels[person.id]! - minLevel; // Normalize levels to start from 0
      nodesByLevel.putIfAbsent(level, () => []).add(person);
    }
    maxLevel -= minLevel; // Normalize maxLevel

    // 2. Position nodes from the bottom up (highest generation number first).
    for (int level = maxLevel; level >= 0; level--) {
      double currentX = 0;
      for (final person in nodesByLevel[level] ?? []) {
        if (xOffsets.containsKey(person.id)) {
          currentX = xOffsets[person.id]! + cardWidth + horizontalSpacing;
          continue;
        }

        double childrenCenterX = 0;
        if (person.children.isNotEmpty) {
          // Get the X positions of the first and last child.
          double firstChildX = xOffsets[person.children.first.id] ?? -1;
          double lastChildX = xOffsets[person.children.last.id] ?? -1;

          // If they exist, calculate the center point.
          if (firstChildX != -1 && lastChildX != -1) {
            childrenCenterX = (firstChildX + lastChildX) / 2;
          }
        }

        // Position the person centered above their children, or just at the next available spot
        double selfX;
        if (childrenCenterX > 0) {
          selfX = childrenCenterX;
        } else {
          selfX = currentX;
        }

        if (selfX < currentX) {
          selfX = currentX;
        }
        xOffsets[person.id] = selfX;

        // Position spouses next to the person
        double spouseX = selfX + cardWidth + horizontalSpacing;
        for (final spouse in person.spouses) {
          if (!xOffsets.containsKey(spouse.id)) {
            xOffsets[spouse.id] = spouseX;
            spouseX += cardWidth + horizontalSpacing;
          }
        }
        currentX = spouseX;
      }
    }

    // 3. Create the final PositionedPerson objects and calculate total size.
    double totalWidth = 0;
    double totalHeight = 0;

    for (final entry in xOffsets.entries) {
      final personId = entry.key;
      final x = entry.value;
      final person = queue.firstWhere((p) => p.id == personId);
      final level = levels[personId]! - minLevel;
      final y = level * (cardHeight + verticalSpacing);

      positionedPeople[personId] = PositionedPerson(person, Offset(x, y));

      if (x + cardWidth > totalWidth) totalWidth = x + cardWidth;
      if (y + cardHeight > totalHeight) totalHeight = y + cardHeight;
    }

    return {
      'people': positionedPeople.values.toList(),
      'size': Size(totalWidth, totalHeight),
    };
  }

  // --- REWRITTEN & CORRECTED: Build Cards ---
  List<Widget> _buildCards(List<PositionedPerson> positionedPeople, PersonSelectedCallback onSelect, Offset offset, MahramLogic? mahramLogic, String? waliId) {
    return positionedPeople.map((p) {
      final MahramStatus status = mahramLogic?.getStatus(p.person) ?? MahramStatus.notApplicable;

      // Determine if the card should be highlighted based on mode
      bool isHighlighted = false;
      if (widget.mode == TreeMode.selectingParent) isHighlighted = true;
      if (widget.mode == TreeMode.selectingPartner) isHighlighted = true;
      if (widget.mode == TreeMode.selectingChild) isHighlighted = true;

      // Determine if the card is tappable
      bool canTap = widget.mode != TreeMode.viewing || widget.mahramCheckPersonId != null || widget.waliCheckPersonId != null;

      return Positioned(
        left: p.position.dx + offset.dx,
        top: p.position.dy + offset.dy,
        child: _buildPersonCard(
          person: p.person,
          status: status,
          isHighlighted: isHighlighted,
          isWali: p.person.id == waliId,
          onTap: canTap ? () => onSelect(p.person.id, p.person.name) : null,
        ),
      );
    }).toList();
  }


  List<Widget> _buildLines(List<PositionedPerson> positionedPeople, Offset offset) {
    final List<Widget> lines = [];
    final Map<String, Offset> positions = {for (var p in positionedPeople) p.person.id: p.position};
    final Set<String> processedParentalUnits = {}; // Prevents drawing child lines multiple times

    for (final posPerson in positionedPeople) {
      final person = posPerson.person;
      final personPos = posPerson.position;

      // --- 1. Draw Line Connecting Spouses (This part is already good) ---
      for (final spouse in person.spouses) {
        final spousePos = positions[spouse.id];
        // Draw only once to avoid duplicate lines, using string comparison
        if (spousePos != null && person.id.compareTo(spouse.id) < 0) {
          lines.add(_Line(
            start: Offset(personPos.dx + cardWidth, personPos.dy + (cardHeight / 2)) + offset,
            end: Offset(spousePos.dx, spousePos.dy + (cardHeight / 2)) + offset,
          ));
        }
      }

      // --- 2. Draw Lines Connecting Parents to Children (NEW LOGIC) ---
      if (person.children.isNotEmpty) {
        // Create a unique key for the parental unit (e.g., "fatherId_motherId")
        final p1 = person;
        final p2 = person.spouses.isNotEmpty ? person.spouses.first : null;
        final parentKey = p2 != null
            ? (p1.id.compareTo(p2.id) < 0 ? '${p1.id}_${p2.id}' : '${p2.id}_${p1.id}')
            : p1.id;

        // If we've already drawn the lines for this set of parents, skip.
        if (processedParentalUnits.contains(parentKey)) {
          continue;
        }
        processedParentalUnits.add(parentKey);


        // --- Calculate the Junction Point ---
        final p1Pos = positions[p1.id]!;
        final p2Pos = p2 != null ? positions[p2.id] : null;

        double junctionX;
        // If there are two parents, the junction is in the middle of their connecting line.
        if (p2Pos != null) {
          final spouseLineStartX = p1Pos.dx < p2Pos.dx ? p1Pos.dx + cardWidth : p2Pos.dx + cardWidth;
          final spouseLineEndX = p1Pos.dx < p2Pos.dx ? p2Pos.dx : p1Pos.dx;
          junctionX = (spouseLineStartX + spouseLineEndX) / 2;
        } else {
          // If there is only one parent, the junction is below the middle of their card.
          junctionX = p1Pos.dx + (cardWidth / 2);
        }

        final junctionY = p1Pos.dy + cardHeight + (verticalSpacing / 2);
        final verticalDropStart = Offset(junctionX, p1Pos.dy + (cardHeight / 2));
        final verticalDropEnd = Offset(junctionX, junctionY);

        // Draw the main vertical "drop line" from the parents.
        lines.add(_Line(start: verticalDropStart + offset, end: verticalDropEnd + offset));


        // --- Connect Children to the Junction ---
        for (final child in person.children) {
          final childPos = positions[child.id];
          if (childPos != null) {
            final childCenterX = childPos.dx + (cardWidth / 2);
            final childTopY = childPos.dy;

            // Draw vertical line from child up to the horizontal bar
            lines.add(_Line(
              start: Offset(childCenterX, childTopY) + offset,
              end: Offset(childCenterX, junctionY) + offset,
            ));
            // Draw horizontal bar from the main drop line to the child's vertical line
            lines.add(_Line(
              start: Offset(junctionX, junctionY) + offset,
              end: Offset(childCenterX, junctionY) + offset,
            ));
          }
        }
      }
    }
    return lines;
  }



  // --- The person card widget (NO CHANGES NEEDED HERE) ---
  // In lib/family_tree_view.dart

  Widget _buildPersonCard({required Person person, required MahramStatus status, VoidCallback? onTap, required bool isHighlighted, required bool isWali}) {
    final bool isSelecting = widget.mode != TreeMode.viewing;
    final bool isSelectable = isSelecting && widget.mahramCheckPersonId == null;
    final bool isMahramFocusPerson = person.id == widget.mahramCheckPersonId;
    final bool isWaliFocusPerson = person.id == widget.waliCheckPersonId;
    // Define the icon based on gender
    IconData getIcon() {
      if (person.gender == 'Male') return Icons.man;
      if (person.gender == 'Female') return Icons.woman;
      return Icons.person;
    }

    // Define the profile picture widget
    Widget profilePicture = person.profilePicUrl != null
        ? CircleAvatar(
      radius: 30,
      backgroundImage: NetworkImage(person.profilePicUrl!),
    )
        : CircleAvatar(
      radius: 30,
      backgroundColor: Colors.grey.shade300,
      child: Icon(getIcon(), size: 35, color: Colors.grey.shade800),
    );

    Color cardColor;
    Color borderColor;

    switch (status) {
      case MahramStatus.self:
        cardColor = Colors.blue.shade100;
        borderColor = Colors.blue.shade700;
        break;
      case MahramStatus.mahram:
        cardColor = Colors.green.shade100;
        borderColor = Colors.green.shade700;
        break;
      case MahramStatus.nonMahram:
        cardColor = Colors.red.shade100;
        borderColor = Colors.red.shade700;
        break;
      case MahramStatus.notApplicable:
        cardColor = Colors.white;
        borderColor = isSelectable ? Colors.green : Colors.transparent;
        break;
    }

    if (isWaliFocusPerson) {
      cardColor = Colors.purple.shade100; // Let's use purple for the woman
      borderColor = Colors.purple.shade700;
    }
    else if (isWali) {
    cardColor = Colors.blue.shade100;
    borderColor = Colors.blue.shade700;
    }
    // This overrides the 'notApplicable' case from the mahram switch.
    else if (isMahramFocusPerson) {
      cardColor = Colors.blue.shade100;
      borderColor = Colors.blue.shade700;
    }

    return SizedBox(
      width: cardWidth,
      height: cardHeight,
      child: Card(
        elevation: isSelectable ? 8.0 : 4.0,
        color: cardColor,// Highlight the focus person
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: borderColor,
            width: status != MahramStatus.notApplicable ? 2.0 : 3.0,          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            // Use the onTap provided by the parent. It is already configured
            // to be null when in mahram mode.
            onTap: isSelectable ? onTap : () {
              // If not in selection mode, navigate to the detail page.
              if (widget.mode == TreeMode.viewing && widget.mahramCheckPersonId == null) {
                context.push('${AppRoutes.person}/${person.id}');
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  profilePicture,
                  const SizedBox(height: 12),
                  Text(
                    person.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  if (person.dob != null)
                    Text(
                      person.dob!,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

}

// --- REWRITTEN: A simple line widget using CustomPaint ---
class _Line extends StatelessWidget {
  final Offset start;
  final Offset end;
  const _Line({required this.start, required this.end});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LinePainter(start, end),
    );
  }
}

class _LinePainter extends CustomPainter {
  final Offset start;
  final Offset end;
  _LinePainter(this.start, this.end);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey.shade500
      ..strokeWidth = 2.0;
    canvas.drawLine(start, end, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// In lib/family_tree_view.dart

// ... after the _LinePainter class ...

// ##################################################################
// #                  CORE MAHRAM DETERMINATION LOGIC               #
// ##################################################################
/*
class MahramLogic {
  final Person focusPerson;
  final Map<String, Person> allPeople;

  MahramLogic({required this.focusPerson, required this.allPeople});

  /// The main function to determine the status between the focusPerson and another person.
  MahramStatus getStatus(Person otherPerson) {
    if (focusPerson.id == otherPerson.id) {
      return MahramStatus.self;
    }

    // A person is a mahram to their opposite gender if any of the checks pass.
    if (focusPerson.gender != otherPerson.gender) {
      if (_isAscendantOrDescendant(focusPerson, otherPerson) ||
          _isSibling(focusPerson, otherPerson) ||
          _isAuntOrUncle(focusPerson, otherPerson) ||
          _isNieceOrNephew(focusPerson, otherPerson) ||
          _isMahramByMarriage(focusPerson, otherPerson)) {
        return MahramStatus.mahram;
      }
    }

    // If none of the mahram conditions are met, they are non-mahram.
    return MahramStatus.nonMahram;
  }

  /// Checks for parents, grandparents, children, grandchildren, etc.
  bool _isAscendantOrDescendant(Person a, Person b) {
    // Is 'b' an ascendant of 'a'? (e.g., b is a's parent or grandparent)
    Person? current = a;
    while (current != null) {
      if (current.father?.id == b.id || current.mother?.id == b.id) return true;
      // To check grandparents, we need to traverse up. We'll check one level for simplicity.
      if(current.father?.father?.id == b.id) return true;
      if(current.father?.mother?.id == b.id) return true;
      if(current.mother?.father?.id == b.id) return true;
      if(current.mother?.mother?.id == b.id) return true;

      // To check further up, a recursive function would be needed, but this covers 2 generations.
      current = null; // End loop for now.
    }

    // Is 'b' a descendant of 'a'? (e.g., b is a's child or grandchild)
    for (final child in a.children) {
      if (child.id == b.id) return true;
      for (final grandchild in child.children) {
        if (grandchild.id == b.id) return true;
      }
    }
    return false;
  }

  /// Checks for full or half-siblings.
  bool _isSibling(Person a, Person b) {
    // They are siblings if they share at least one parent and are not the same person.
    final hasFatherA = a.father != null;
    final hasFatherB = b.father != null;
    final hasMotherA = a.mother != null;
    final hasMotherB = b.mother != null;

    if (hasFatherA && hasFatherB && a.father!.id == b.father!.id) return true;
    if (hasMotherA && hasMotherB && a.mother!.id == b.mother!.id) return true;

    return false;
  }

  /// Checks if 'b' is an aunt or uncle to 'a'.
  bool _isAuntOrUncle(Person a, Person b) {
    // 'b' is an uncle/aunt of 'a' if 'b' is a sibling of 'a's parents.
    if (a.father != null && _isSibling(a.father!, b)) return true;
    if (a.mother != null && _isSibling(a.mother!, b)) return true;
    return false;
  }

  /// Checks if 'b' is a niece or nephew to 'a'.
  bool _isNieceOrNephew(Person a, Person b) {
    // 'b' is a niece/nephew of 'a' if 'a' is a sibling of 'b's parents.
    return _isAuntOrUncle(b, a);
  }

  /// Checks for mahrams by marriage (in-laws).
  /// This is a simplified version and doesn't include spouses of descendants/ascendants yet.
  bool _isMahramByMarriage(Person a, Person b) {
    // For simplicity, we're assuming a 'spouse_id' field might exist.
    // This part is complex and will be expanded later.
    // Example check: Is 'b' the parent of 'a's spouse? (mother/father-in-law)
    // This requires a spouse relationship to be defined in your data.
    return false; // Placeholder for now
  }
}*/
// In C:/NasabNet/lib/family_tree_view.dart

// ##################################################################
// #            CORRECTED CORE MAHRAM DETERMINATION LOGIC           #
// ##################################################################

class MahramLogic {
  final Person focusPerson;
  final Map<String, Person> allPeople;

  MahramLogic({required this.focusPerson, required this.allPeople});

  /// The main function to determine the status between the focusPerson and another person.
  MahramStatus getStatus(Person otherPerson) {
    if (focusPerson.id == otherPerson.id) {
      return MahramStatus.self;
    }

    // --- CORRECTED LOGIC ---
    // A person is a mahram if they fall into any of the forbidden categories,
    // regardless of gender.

    if (_isDirectLine(focusPerson, otherPerson) ||   // Ascendants and Descendants
        _isSibling(focusPerson, otherPerson) ||          // Siblings
        _isAuntOrUncle(focusPerson, otherPerson) ||      // Siblings of Ascendants
        _isNieceOrNephew(focusPerson, otherPerson) ||    // Children of Siblings
        _isMahramByMarriage(focusPerson, otherPerson))   // Mahrams by Affinity
        {
      return MahramStatus.mahram;
    }

    // If none of the mahram conditions are met, they are non-mahram.
    return MahramStatus.nonMahram;
  }

  /// Checks for anyone in the direct bloodline: ascendants (parents, grandparents)
  /// and descendants (children, grandchildren).
  bool _isDirectLine(Person a, Person b) {
    // Check if 'b' is an ascendant of 'a' by traversing up from 'a'
    Person? current = a;
    while (current != null) {
      if (current.id == b.id) return true; // Found 'b' in 'a's upward chain

      // For the next iteration, we need to decide which parent to check.
      // This simple loop can only follow one path up. For a full check,
      // we need a recursive helper that avoids re-visiting nodes.
      // Let's use a better recursive approach.
      current = null; // Exit the simple loop.
    }

    // Let's use a clear, recursive checker.
    // Is B an ascendant of A?
    if (_isAscendant(a, b)) return true;

    // Is A an ascendant of B? (Same as B is a descendant of A)
    if (_isAscendant(b, a)) return true;

    return false;
  }

  // REPLACEMENT for _isAscendantRecursive
  bool _isAscendant(Person descendant, Person potentialAscendant) {
    // Base cases for recursion
    if (descendant.id == potentialAscendant.id) return true;
    if (descendant.father == null && descendant.mother == null) return false;

    // Recursive step: check the father's side
    if (descendant.father != null) {
      if (_isAscendant(descendant.father!, potentialAscendant)) {
        return true;
      }
    }
    // Recursive step: check the mother's side
    if (descendant.mother != null) {
      if (_isAscendant(descendant.mother!, potentialAscendant)) {
        return true;
      }
    }

    return false;
  }


  /// Checks for full or half-siblings.
  bool _isSibling(Person a, Person b) {
    // Cannot be a sibling to oneself
    if (a.id == b.id) return false;

    // They are siblings if they share at least one non-null parent.
    bool hasSameFather = a.father != null && b.father != null && a.father!.id == b.father!.id;
    bool hasSameMother = a.mother != null && b.mother != null && a.mother!.id == b.mother!.id;

    return hasSameFather || hasSameMother;
  }

  /// Checks if 'b' is an aunt or uncle to 'a'.
  /// This means 'b' is a sibling of 'a's parents.
  bool _isAuntOrUncle(Person a, Person b) {
    if (a.father != null && _isSibling(a.father!, b)) return true;
    if (a.mother != null && _isSibling(a.mother!, b)) return true;
    return false;
  }

  /// Checks if 'b' is a niece or nephew to 'a'.
  /// This means 'a' is a sibling of 'b's parents.
  bool _isNieceOrNephew(Person a, Person b) {
    return _isAuntOrUncle(b, a);
  }

  /// Checks for mahrams by marriage (in-laws).
  /// This implementation is still basic and needs your 'spouse' data to be linked.
  bool _isMahramByMarriage(Person a, Person b) {
    // This logic relies on having a `spouse_id` field in your Firestore documents
    // and a `spouse` property in your `Person` model.
    // Let's assume you have a `List<Person> spouses` on your Person model.

    for (final spouse in a.spouses) {
      // Rule: Spouse's ascendants (mother/father-in-law) are mahram.
      if (_isAscendant(spouse, b)) return true;

      // Rule: Spouse's descendants from another marriage (step-children) are mahram.
      for (final child in spouse.children) {
        // Check if the child is not also `a`'s child
        if (child.father?.id != a.id && child.mother?.id != a.id) {
          if (child.id == b.id) return true;
        }
      }
    }

    // Rule: Spouses of ascendants (step-parents) are mahram.
    if (a.father?.spouses.any((spouse) => spouse.id == b.id) ?? false) return true;
    if (a.mother?.spouses.any((spouse) => spouse.id == b.id) ?? false) return true;

    // Rule: Spouses of descendants (daughter/son-in-law) are mahram.
    for (final child in a.children) {
      if (child.spouses.any((spouse) => spouse.id == b.id)) return true;
    }


    return false;
  }
}