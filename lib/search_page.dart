// lib/search_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import './app_router.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// --- The Core Search Logic ---
  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // We will search for names that are >= the query and < the query + a special character.
      // This is a common and efficient way to implement "starts with" searches in Firestore.
      final snapshot = await FirebaseFirestore.instance
          .collection('family_members')
          .where('name', isGreaterThanOrEqualTo: query)
          .where('name', isLessThan: '${query}z') // A simple trick for starts-with
          .limit(15) // Limit the number of results to avoid fetching too much data
          .get();

      setState(() {
        _searchResults = snapshot.docs.map((doc) {
          // Return a map containing the name and the document ID
          return {
            'id': doc.id,
            'name': doc.data()['name'] ?? 'No Name',
          };
        }).toList();
      });

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error searching: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // The search bar will be in the title of the AppBar
        title: TextField(
          controller: _searchController,
          autofocus: true, // Automatically focus the search bar when the page opens
          decoration: InputDecoration(
            hintText: 'Search by name...',
            border: InputBorder.none, // No underline in the app bar
            suffixIcon: IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                // Manually trigger search when the icon is pressed
                _performSearch(_searchController.text);
                // Hide the keyboard
                FocusScope.of(context).unfocus();
              },
            ),
          ),
          // Perform search automatically as the user types
          onChanged: _performSearch,
          // Perform search when user submits from keyboard
          onSubmitted: (value) {
            FocusScope.of(context).unfocus();
          },
        ),
      ),
      body: _buildResultsBody(),
    );
  }

  /// --- Helper method to build the body content ---
  Widget _buildResultsBody() {
    // If loading, show a spinner
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // If there's no input text yet, show a suggestion message
    if (_searchController.text.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search, size: 80, color: Colors.grey),
            SizedBox(height: 16),
            Text('Start typing to find a person', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    // If there are no results, show a "not found" message
    if (_searchResults.isEmpty) {
      return const Center(
        child: Text('No results found.', style: TextStyle(fontSize: 16, color: Colors.grey)),
      );
    }

    // If we have results, display them in a ListView
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final result = _searchResults[index];
        return ListTile(
          leading: const Icon(Icons.person),
          title: Text(result['name']),
          onTap: () {
            final personId = result['id'];
            context.push('${AppRoutes.person}/$personId');
          },
        );
      },
    );
  }
}
