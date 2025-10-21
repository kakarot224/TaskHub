import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid;
  final String email;
  final String name;
  final String role;  // Ex: 'admin', 'member'

  AppUser({
    required this.uid,
    required this.email,
    this.name = '',
    this.role = 'member',
  });

  // From Firestore
  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AppUser(
      uid: doc.id,
      email: data['email'] ?? '',
      name: data['name'] ?? '',
      role: data['role'] ?? 'member',
    );
  }

  AppUser copyWith({String? name, String? role}) {
    return AppUser(
      uid: uid,
      email: email,
      name: name ?? this.name,
      role: role ?? this.role,
    );
  }

  // To Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'name': name,
      'role': role,
    };
  }
}