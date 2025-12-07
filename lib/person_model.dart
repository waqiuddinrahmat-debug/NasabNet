// lib/person_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class Person {
  final String id;
  final String name;
  final String dob;
  final String? gender;
  String? profilePicUrl;

  // These will hold the fully fetched Person objects for the parents
  Person? father;
  Person? mother;
  List<Person> children = [];
  List<Person> spouses = [];
  List<Person?> get parents => [father, mother];

  Person({
    required this.id,
    required this.name,
    required this.dob,
    this.gender,
    this.profilePicUrl,
    this.father,
    this.mother,
  });

  // A factory constructor to create a Person from a Firestore document
  factory Person.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Person(
      id: doc.id,
      name: data['name'] ?? 'N/A',
      dob: data['dob'] ?? 'N/A',
      gender: data['gender'],
      profilePicUrl: data['profile_pic_url'],
    );
  }
}
