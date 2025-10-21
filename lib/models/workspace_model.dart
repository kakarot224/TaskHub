import 'package:cloud_firestore/cloud_firestore.dart';

class Workspace {
  final String id;
  final String name;
  final String? description;
  final String ownerUid;
  final List<String> members;
  final Timestamp? createdAt;

  Workspace({
    required this.id,
    required this.name,
    required this.ownerUid,
    this.description,
    this.members = const [],
    this.createdAt,
  });

  factory Workspace.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Workspace(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'],
      ownerUid: data['ownerUid'] ?? '',
      members: List<String>.from(data['members'] ?? []),
      createdAt: data['createdAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'ownerUid': ownerUid,
      'members': members,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
    };
  }
}