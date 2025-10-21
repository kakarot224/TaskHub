// lib/repositories/task_repository.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/task_model.dart';
import 'task_prefs_repository.dart';
import 'task_sync_service.dart';

class TaskRepository {
  final TaskPrefsRepository localRepo;
  final TaskSyncService syncService;

  TaskRepository({
    required this.localRepo,
    required this.syncService,
  });

  /// 🔹 Ajouter une nouvelle tâche
  Future<void> addTask(Task task) async {
    final newTask = task.id.isEmpty
        ? task.copyWith(id: DateTime.now().millisecondsSinceEpoch.toString())
        : task;
    await localRepo.saveTask(newTask);
    await syncService.syncLocalToFirestore();
  }

  /// 🔹 Mettre à jour une tâche existante
  Future<void> updateTask(Task task) async {
    await localRepo.saveTask(task);
    await syncService.syncLocalToFirestore();
  }

  /// 🔹 Mettre à jour uniquement le status d'une tâche
  Future<void> updateTaskStatus(String taskId, String newStatus) async {
    final tasks = await localRepo.getAllTasks();
    final index = tasks.indexWhere((t) => t.id == taskId);
    if (index >= 0) {
      final updatedTask = tasks[index].copyWith(
        status: newStatus,
        completed: newStatus.toLowerCase() == 'done' || newStatus.toLowerCase() == 'terminé',
      );
      await updateTask(updatedTask);
    }
  }

  /// 🔹 Supprimer une tâche
  Future<void> deleteTask(String id) async {
    await localRepo.deleteTask(id);
    await syncService.syncLocalToFirestore();
  }

  /// 🔹 Récupérer toutes les tâches pour un workspace
  Future<List<Task>> getAllTasks({String? workspaceId}) async {
    await syncService.syncFirestoreToLocal();
    return await localRepo.getAllTasks(workspaceId: workspaceId);
  }

  /// 🔹 Retourne un stream filtré par workspace
  Stream<List<Task>> getTasksByWorkspace(String workspaceId) {
    return syncService.listenFirestoreTasks().map(
      (tasks) => tasks.where((t) => t.workspaceId == workspaceId).toList(),
    );
  }

  /// 🔹 Synchronisation complète
  Future<void> fullSync() async {
    await syncService.fullSync();
  }
}
