// In C:/NasabNet/lib/person_detail_page.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PersonDetailPage extends StatefulWidget {
  final String personId;

  const PersonDetailPage({
    super.key,
    required this.personId,
  });

  @override
  State<PersonDetailPage> createState() => _PersonDetailPageState();
}

class _PersonDetailPageState extends State<PersonDetailPage> {
  late Future<DocumentSnapshot> _personDataFuture;
  late Future<QuerySnapshot> _memoriesFuture;
  late final Future<String?> _userRoleFuture;

  @override
  void initState() {
    super.initState();
    _fetchData();
    _userRoleFuture = _fetchUserRole();
  }

  Future<String?> _fetchUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    return userDoc.data()?['role'] as String?;
  }

  void _fetchData() {
    _personDataFuture = FirebaseFirestore.instance
        .collection('family_members')
        .doc(widget.personId)
        .get();
    _memoriesFuture = FirebaseFirestore.instance
        .collection('family_members')
        .doc(widget.personId)
        .collection('memories')
        .orderBy('createdAt', descending: true)
        .get();
  }

  void _refreshPage() {
    setState(() {
      _fetchData();
    });
  }

  Future<void> _uploadMemory() async {
    // This method's logic remains the same
    final picker = ImagePicker();
    final XFile? media = await picker.pickMedia(maxWidth: 1024, imageQuality: 80);
    if (media == null) return;
    final File mediaFile = File(media.path);
    final isVideo = media.mimeType?.startsWith('video/') ?? false;
    try {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uploading memory...')));
      final storageRef = FirebaseStorage.instance.ref().child('memories').child(widget.personId).child('${DateTime.now().millisecondsSinceEpoch}');
      await storageRef.putFile(mediaFile);
      final String downloadUrl = await storageRef.getDownloadURL();
      await FirebaseFirestore.instance.collection('family_members').doc(widget.personId).collection('memories').add({
        'url': downloadUrl,
        'type': isVideo ? 'video' : 'image',
        'createdAt': FieldValue.serverTimestamp(),
      });
      _refreshPage();
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Memory added successfully!'), backgroundColor: Colors.green));
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Upload failed: ${e.message}"), backgroundColor: Colors.red));
      }
    }
  }

  // --- UPDATED: Now used for the main profile picture ---
  Future<void> _uploadProfilePicture() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 70);
    if (image == null) return;
    final File imageFile = File(image.path);
    try {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uploading picture...')));
      final storageRef = FirebaseStorage.instance.ref().child('profile_pics').child('${widget.personId}.jpg'); // Use a consistent name
      await storageRef.putFile(imageFile);
      final String downloadUrl = await storageRef.getDownloadURL();
      await FirebaseFirestore.instance.collection('family_members').doc(widget.personId).update({'profile_pic_url': downloadUrl});
      _refreshPage();
      if(mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile picture updated!'), backgroundColor: Colors.green));
      }
    } on FirebaseException catch (e) {
      if(mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Upload failed: ${e.message}"), backgroundColor: Colors.red));
      }
    }
  }

  // --- NEW: Method to show the edit dialog ---
  Future<void> _showEditDetailsDialog(Map<String, dynamic> currentData) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => _EditDetailDialog(
        personId: widget.personId,
        currentData: currentData,
      ),
    );

    // If the dialog returns true, it means data was saved, so we refresh.
    if (result == true) {
      _refreshPage();
    }
  }

  Future<void> _deletePerson() async {
    // This method's logic remains the same
    final bool? confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Confirm Deletion'), content: const Text('Are you sure you want to permanently delete this person? This cannot be undone.'), actions: [TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text('Delete', style: TextStyle(color: Colors.red.shade700)))]));
    if (confirm != true) return;
    try {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deleting person...')));
      final functions = FirebaseFunctions.instance;
      await functions.httpsCallable('deletePersonAndCleanup').call({'personId': widget.personId});
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Person deleted successfully.'), backgroundColor: Colors.green));
        context.pop();
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Deletion failed: ${e.message}'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<DocumentSnapshot>(
        future: _personDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Scaffold(appBar: AppBar(), body: const Center(child: Text("Person not found.")));
          }

          final personData = snapshot.data!.data() as Map<String, dynamic>;
          final String name = personData['name'] ?? 'N/A';
          final String? profilePicUrl = personData['profile_pic_url'];
          final String? gender = personData['gender'];

          // --- NEW: Extract new fields ---
          final String dob = personData['dob'] ?? 'Not set';
          final String? dod = personData['date_of_death'];
          final String? pob = personData['place_of_birth'];
          final String? biography = personData['biography'];

          IconData getIcon() {
            if (gender == 'Male') return Icons.man;
            if (gender == 'Female') return Icons.woman;
            return Icons.person;
          }

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 300.0,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(name, style: const TextStyle(shadows: [Shadow(blurRadius: 8)])),
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      profilePicUrl != null
                          ? Image.network(profilePicUrl, fit: BoxFit.cover, errorBuilder: (c, e, s) => Icon(getIcon(), size: 150, color: Colors.grey.shade400))
                          : Icon(getIcon(), size: 150, color: Colors.grey.shade400),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black87],
                            stops: [0.5, 1.0],
                          ),
                        ),
                      ),
                      // --- NEW: Edit Profile Picture Button ---

                    ],
                  ),
                ),
                actions: [
                  FutureBuilder<String?>(
                    future: _userRoleFuture,
                    builder: (context, roleSnapshot) {
                      if (roleSnapshot.data != 'user') {
                        // Show buttons only if role is NOT 'user'
                        return Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: _uploadProfilePicture,
                              tooltip: 'Change Profile Picture',
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'delete') _deletePerson();
                              },
                              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                PopupMenuItem<String>(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete_forever, color: Colors.red.shade700),
                                    title: Text('Delete Person', style: TextStyle(color: Colors.red.shade700)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }
                      return const SizedBox.shrink(); // Return an empty widget for 'user' role
                    },
                  ),
                ],
              ),
              SliverList(
                delegate: SliverChildListDelegate(
                  [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Card(
                        elevation: 2,
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            // --- NEW: Richer detail list ---
                            _DetailListItem(icon: Icons.cake_outlined, title: 'Born', subtitle: dob),
                            if (dod != null && dod.isNotEmpty)
                              _DetailListItem(icon: Icons.event_busy_outlined, title: 'Died', subtitle: dod, isDeceased: true),
                            if (pob != null && pob.isNotEmpty)
                              _DetailListItem(icon: Icons.location_on_outlined, title: 'Place of Birth', subtitle: pob),
                            if (biography != null && biography.isNotEmpty)
                              _DetailListItem(icon: Icons.book_outlined, title: 'Biography', subtitle: biography, isLongText: true),
                            const Divider(height: 1),
                            // --- NEW: Edit Details Button ---
                            FutureBuilder<String?>(
                              future: _userRoleFuture,
                              builder: (context, roleSnapshot) {
                                if (roleSnapshot.data != 'user') {
                                  return ListTile(
                                    onTap: () => _showEditDetailsDialog(personData),
                                    leading: const Icon(Icons.edit_note, color: Colors.green),
                                    title: const Text('Edit Details', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                  );
                                }
                                return const SizedBox.shrink(); // Hide for 'user' role
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Memories', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(Icons.add_photo_alternate, color: Colors.green),
                            onPressed: _uploadMemory,
                            tooltip: 'Add a memory',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              FutureBuilder<QuerySnapshot>(
                future: _memoriesFuture,
                builder: (context, mediaSnapshot) {
                  // ... (Memories gallery logic remains the same)
                  if (mediaSnapshot.connectionState == ConnectionState.waiting) {
                    return const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(32.0), child: CircularProgressIndicator())));
                  }
                  if (!mediaSnapshot.hasData || mediaSnapshot.data!.docs.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 40.0, horizontal: 16),
                          child: Text("No memories yet. Add one!", style: TextStyle(color: Colors.grey)),
                        ),
                      ),
                    );
                  }
                  final memories = mediaSnapshot.data!.docs;
                  return SliverPadding(
                    padding: const EdgeInsets.all(16.0),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
                      delegate: SliverChildBuilderDelegate(
                            (context, index) {
                          final memory = memories[index].data() as Map<String, dynamic>;
                          final url = memory['url'];
                          final isVideo = memory['type'] == 'video';
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(8.0),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(url, fit: BoxFit.cover, errorBuilder: (c, e, s) => const Icon(Icons.broken_image)),
                                if (isVideo) const Center(child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 40)),
                              ],
                            ),
                          );
                        },
                        childCount: memories.length,
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

// --- NEW HELPER WIDGET for displaying details ---
class _DetailListItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDeceased;
  final bool isLongText;

  const _DetailListItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isDeceased = false,
    this.isLongText = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: isDeceased ? Colors.grey.shade700 : Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text(
        subtitle,
        maxLines: isLongText ? 10 : 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 16, color: Colors.black87),
      ),
      dense: isLongText,
    );
  }
}


// --- NEW WIDGET: The Edit Details Dialog ---
class _EditDetailDialog extends StatefulWidget {
  final String personId;
  final Map<String, dynamic> currentData;

  const _EditDetailDialog({required this.personId, required this.currentData});

  @override
  State<_EditDetailDialog> createState() => _EditDetailDialogState();
}

class _EditDetailDialogState extends State<_EditDetailDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _dobController;
  late TextEditingController _dodController;
  late TextEditingController _pobController;
  late TextEditingController _bioController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentData['name']);
    _dobController = TextEditingController(text: widget.currentData['dob']);
    _dodController = TextEditingController(text: widget.currentData['date_of_death']);
    _pobController = TextEditingController(text: widget.currentData['place_of_birth']);
    _bioController = TextEditingController(text: widget.currentData['biography']);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dobController.dispose();
    _dodController.dispose();
    _pobController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _saveDetails() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final updatedData = {
        'name': _nameController.text.trim(),
        'dob': _dobController.text.trim(),
        'date_of_death': _dodController.text.trim(),
        'place_of_birth': _pobController.text.trim(),
        'biography': _bioController.text.trim(),
      };
      await FirebaseFirestore.instance.collection('family_members').doc(widget.personId).update(updatedData);

      if (mounted) {
        Navigator.of(context).pop(true); // Pop with 'true' to signal a successful save
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Details saved!'), backgroundColor: Colors.green));
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        Navigator.of(context).pop(false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: ${e.message}'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Details'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Full Name'),
                validator: (v) => v!.isEmpty ? 'Name cannot be empty' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dobController,
                decoration: const InputDecoration(labelText: 'Date of Birth (e.g., 01 Jan 2000)'),
                validator: (v) => v!.isEmpty ? 'Date of Birth cannot be empty' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dodController,
                decoration: const InputDecoration(labelText: 'Date of Death (Optional)'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _pobController,
                decoration: const InputDecoration(labelText: 'Place of Birth (Optional)'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _bioController,
                decoration: const InputDecoration(labelText: 'Biography (Optional)'),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _isLoading ? null : _saveDetails,
          child: _isLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save'),
        ),
      ],
    );
  }
}
