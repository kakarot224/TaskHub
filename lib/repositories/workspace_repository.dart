// lib/repositories/workspace_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/workspace_model.dart';

class WorkspaceRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Collections
  final String _collection = 'workspaces';
  final String _usersCollection = 'users';
  final String _invitationsCollection = 'invitations';

  /// 🔹 Crée un workspace et ajoute le propriétaire comme membre
  Future<Workspace> createWorkspace(
    String name,
    String ownerUid, {
    String? description,
  }) async {
    if (name.trim().isEmpty) {
      throw Exception('Le nom de l\'espace ne peut pas être vide.');
    }

    print('🔧 Création du workspace "$name" pour l\'utilisateur $ownerUid');

    final docRef = await _firestore.collection(_collection).add({
      'name': name.trim(),
      'description': description ?? '',
      'members': [ownerUid],
      'ownerUid': ownerUid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    print('✅ Workspace créé avec ID: ${docRef.id}');

    // Attendre que le document soit complètement écrit
    await Future.delayed(const Duration(milliseconds: 500));

    final doc = await docRef.get();
    return Workspace.fromFirestore(doc);
  }

  /// 🔹 Met à jour un workspace existant
  Future<void> updateWorkspace({
    required String workspaceId,
    required String name,
    String? description,
  }) async {
    if (name.trim().isEmpty) {
      throw Exception('Le nom de l\'espace ne peut pas être vide.');
    }

    final docRef = _firestore.collection(_collection).doc(workspaceId);
    final doc = await docRef.get();
    if (!doc.exists) throw Exception('Workspace introuvable');

    await docRef.update({
      'name': name.trim(),
      'description': description ?? '',
    });

    print('✅ Workspace $workspaceId mis à jour');
  }

  /// 🔹 Invite un membre via son UID
  Future<void> inviteMemberByUid(String workspaceId, String memberUid) async {
    final docRef = _firestore.collection(_collection).doc(workspaceId);
    final doc = await docRef.get();
    if (!doc.exists) throw Exception('Workspace introuvable');

    await docRef.update({
      'members': FieldValue.arrayUnion([memberUid]),
    });

    print('✅ Membre $memberUid ajouté au workspace $workspaceId');
  }

  /// 🔹 Invite un membre via son email avec token unique
  Future<void> inviteByEmail(String workspaceId, String email, {required String token}) async {
    final q = await _firestore
        .collection(_usersCollection)
        .where('email', isEqualTo: email)
        .limit(1)
        .get();

    if (q.docs.isNotEmpty) {
      final foundUid = q.docs.first.id;
      await inviteMemberByUid(workspaceId, foundUid);
    } else {
      await _firestore.collection(_invitationsCollection).add({
        'workspaceId': workspaceId,
        'email': email,
        'token': token,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// 🔹 Récupère les workspaces où l'utilisateur est membre (CORRIGÉ)
  Future<List<Workspace>> getUserWorkspaces(String userUid) async {
    try {
      print('🔍 Recherche des workspaces pour userId: $userUid');

      final query = await _firestore
          .collection(_collection)
          .where('members', arrayContains: userUid)
          .get();

      print('✅ ${query.docs.length} workspace(s) trouvé(s)');

      if (query.docs.isEmpty) {
        print('⚠️ Aucun workspace trouvé. Vérifiez que l\'utilisateur a créé ou été ajouté à un workspace.');
      }

      final workspaces = query.docs
          .map((d) => Workspace.fromFirestore(d))
          .toList();

      // Affiche les détails pour debug
      for (var w in workspaces) {
        print('  📁 ${w.name} (ID: ${w.id})');
      }

      return workspaces;
    } catch (e) {
      print('❌ Erreur getUserWorkspaces: $e');
      return [];
    }
  }

  /// 🔹 Récupère un workspace via son ID
  Future<Workspace?> getWorkspaceById(String id) async {
    try {
      final doc = await _firestore.collection(_collection).doc(id).get();
      if (!doc.exists) {
        print('⚠️ Workspace $id introuvable');
        return null;
      }
      return Workspace.fromFirestore(doc);
    } catch (e) {
      print('❌ Erreur getWorkspaceById: $e');
      return null;
    }
  }

  /// 🔹 Récupère l'email d'un utilisateur à partir de son UID
  Future<String?> getUserEmailByUid(String uid) async {
    try {
      final doc = await _firestore.collection(_usersCollection).doc(uid).get();
      if (!doc.exists) return null;
      return doc['email'] as String?;
    } catch (e) {
      print('❌ Erreur getUserEmailByUid: $e');
      return null;
    }
  }

  /// 🔹 Supprime un membre du workspace
  Future<void> removeMember(String workspaceId, String memberUid) async {
    final docRef = _firestore.collection(_collection).doc(workspaceId);
    await docRef.update({
      'members': FieldValue.arrayRemove([memberUid]),
    });
  }

  /// 🔹 Méthode générique pour ajouter un membre (UID)
  Future<void> inviteMember(String workspaceId, String memberUid) async {
    await inviteMemberByUid(workspaceId, memberUid);
  }

  /// 🔹 🔥 Supprime un workspace entier
  Future<void> deleteWorkspace(String workspaceId) async {
    try {
      // Supprimer toutes les tâches du workspace
      final tasksSnapshot = await _firestore
          .collection(_collection)
          .doc(workspaceId)
          .collection('tasks')
          .get();

      final batch = _firestore.batch();
      for (var doc in tasksSnapshot.docs) {
        batch.delete(doc.reference);
      }

      // Supprimer le workspace
      batch.delete(_firestore.collection(_collection).doc(workspaceId));
      await batch.commit();

      print('✅ Workspace $workspaceId supprimé avec toutes ses tâches');
    } catch (e) {
      print('❌ Erreur deleteWorkspace: $e');
      throw Exception('Erreur suppression workspace : $e');
    }
  }
}