import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/task_model.dart';
import '../repositories/task_prefs_repository.dart';

class TaskSyncService {
  final FirebaseFirestore firestore;
  final String userId;
  final String workspaceId;
  final TaskPrefsRepository localRepository;

  TaskSyncService({
    required this.firestore,
    required this.userId,
    required this.workspaceId,
    required this.localRepository,
  });

  /// 🔧 Référence correcte vers les tâches du workspace
  CollectionReference _getTasksCollection() {
    return firestore
        .collection('workspaces')
        .doc(workspaceId)
        .collection('tasks');
  }

  /// 🔄 Synchronisation locale → Firestore
  Future<void> syncLocalToFirestore() async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity == ConnectivityResult.none) return;

    final localTasks = await localRepository.getAllTasks(workspaceId: workspaceId);
    final batch = firestore.batch();
    final tasksRef = _getTasksCollection();

    for (final task in localTasks) {
      final docRef = tasksRef.doc(task.id);
      batch.set(docRef, task.toMap(), SetOptions(merge: true));
    }

    await batch.commit();
  }

  /// ☁️ Synchronisation Firestore → locale
  Future<void> syncFirestoreToLocal() async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity == ConnectivityResult.none) return;

    final snapshot = await _getTasksCollection().get();

    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final task = Task.fromMap(data, fallbackId: doc.id);
      await localRepository.saveTask(task);
    }
  }

  /// 🔁 Synchronisation bidirectionnelle complète
  Future<void> fullSync() async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity == ConnectivityResult.none) return;

    await syncFirestoreToLocal();
    await syncLocalToFirestore();
  }

  /// 👂 Écoute en temps réel les changements Firestore
  Stream<List<Task>> listenFirestoreTasks() {
    return _getTasksCollection().snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => Task.fromMap(doc.data() as Map<String, dynamic>, fallbackId: doc.id))
          .toList();
    });
  }

  // ================================================================
  // 🆕 Méthodes pour compatibilité avec WorkspaceTaskScreen
  // ================================================================

  /// 🔄 Compatibilité : Firestore → Local
  Future<void> syncTasksFromFirestoreToLocal() async {
    await syncFirestoreToLocal();
  }

  /// 💾 Sauvegarde ou met à jour une tâche dans Firestore
  Future<void> saveTaskToFirestore(Task task) async {
    final docRef = _getTasksCollection().doc(task.id);
    await docRef.set(task.toMap(), SetOptions(merge: true));
  }

  /// ❌ Supprime une tâche du Firestore
  Future<void> deleteTaskFromFirestore(String taskId) async {
    final docRef = _getTasksCollection().doc(taskId);
    await docRef.delete();
  }
}