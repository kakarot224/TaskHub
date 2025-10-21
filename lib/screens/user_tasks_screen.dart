import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/task_model.dart';
import '../repositories/task_prefs_repository.dart';

class UserTasksScreen extends StatefulWidget {
  final String? workspaceId;
  const UserTasksScreen({this.workspaceId, super.key});

  @override
  State<UserTasksScreen> createState() => _UserTasksScreenState();
}

class _UserTasksScreenState extends State<UserTasksScreen> {
  final _auth = FirebaseAuth.instance;
  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  StreamSubscription<QuerySnapshot>? _personalSub;
  StreamSubscription<QuerySnapshot>? _workspaceSub;
  List<Task> _tasks = [];

  @override
  void initState() {
    super.initState();
    _initNotifications();
    _listenToTasks();
  }

  @override
  void dispose() {
    _personalSub?.cancel();
    _workspaceSub?.cancel();
    super.dispose();
  }

  Future<void> _initNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(android: androidSettings, iOS: iosSettings);
    await _notificationsPlugin.initialize(initSettings);
  }

  void _listenToTasks() {
    final user = _auth.currentUser;
    if (user == null) return;

    // 🔹 Tâches personnelles : /users/{uid}/tasks
    final personalRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('tasks');
    
    _personalSub = personalRef.snapshots().listen((snapshot) async {
      _updateTasksFromSnapshot(snapshot, isWorkspace: false);
    });

    // 🔹 Tâches de workspace : /workspaces/{workspaceId}/tasks (CORRIGÉ)
    if (widget.workspaceId != null) {
      final workspaceRef = FirebaseFirestore.instance
          .collection('workspaces')
          .doc(widget.workspaceId)
          .collection('tasks');
      
      _workspaceSub = workspaceRef.snapshots().listen((snapshot) async {
        _updateTasksFromSnapshot(snapshot, isWorkspace: true);
      });
    }
  }

  Future<void> _updateTasksFromSnapshot(QuerySnapshot snapshot, {required bool isWorkspace}) async {
    for (var change in snapshot.docChanges) {
      final data = change.doc.data() as Map<String, dynamic>?;
      if (data == null) continue;
    }

    final incoming = snapshot.docs
        .map((d) => Task.fromMap(d.data() as Map<String, dynamic>, fallbackId: d.id))
        .toList();

    setState(() {
      if (isWorkspace) {
        _tasks.removeWhere((t) => t.workspaceId == widget.workspaceId);
      } else {
        final uid = _auth.currentUser?.uid ?? '';
        _tasks.removeWhere((t) => t.workspaceId.isEmpty || t.assignedTo == uid);
      }

      _tasks.addAll(incoming);
      final Map<String, Task> map = {};
      for (final t in _tasks) map[t.id] = t;
      _tasks = map.values.toList();
    });
  }

  Future<void> _updateTaskStatus(Task task, String newStatus) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final markCompleted = newStatus == 'terminé';
      
      // 🔧 Mise à jour dans le bon chemin Firestore
      final ref = task.workspaceId.isNotEmpty
          ? FirebaseFirestore.instance
              .collection('workspaces')
              .doc(task.workspaceId)
              .collection('tasks')
              .doc(task.id)
          : FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('tasks')
              .doc(task.id);

      await ref.update({'status': newStatus, 'completed': markCompleted});
      await TaskPrefsRepository().updateTask(
          task.copyWith(status: newStatus, completed: markCompleted));

      setState(() {
        final idx = _tasks.indexWhere((t) => t.id == task.id);
        if (idx >= 0) {
          _tasks[idx] = _tasks[idx].copyWith(status: newStatus, completed: markCompleted);
        }
      });
    } catch (e) {
      print('❌ Erreur lors de la mise à jour du statut: $e');
    }
  }

  Future<void> _markCompleted(Task task) async => _updateTaskStatus(task, 'terminé');

  @override
  Widget build(BuildContext context) {
    if (_auth.currentUser == null) {
      return const Scaffold(body: Center(child: Text('Utilisateur non connecté')));
    }

    final sorted = [..._tasks];
    sorted.sort((a, b) {
      final da = a.dueDate;
      final db = b.dueDate;
      if (da == null && db == null) return b.id.compareTo(a.id);
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Mes tâches'), centerTitle: true),
      body: sorted.isEmpty
          ? const Center(child: Text('Aucune tâche trouvée'))
          : ListView.builder(
              itemCount: sorted.length,
              itemBuilder: (context, index) {
                final t = sorted[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    title: Text(t.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (t.description.isNotEmpty) Text(t.description),
                        if (t.dueDate != null)
                          Text(
                            'Échéance: ${t.dueDate!.toLocal().toString().split(' ')[0]}',
                            style: const TextStyle(fontSize: 12),
                          ),
                      ],
                    ),
                    leading: IconButton(
                      icon: Icon(
                        t.completed ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: t.completed ? Colors.green : null,
                      ),
                      onPressed: () async {
                        final updated = t.copyWith(
                          completed: !t.completed,
                          status: (!t.completed) ? 'terminé' : 'à faire',
                        );
                        
                        // 🔧 Mise à jour dans le bon chemin
                        final user = _auth.currentUser;
                        if (user != null) {
                          final ref = t.workspaceId.isNotEmpty
                              ? FirebaseFirestore.instance
                                  .collection('workspaces')
                                  .doc(t.workspaceId)
                                  .collection('tasks')
                                  .doc(t.id)
                              : FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(user.uid)
                                  .collection('tasks')
                                  .doc(t.id);
                          
                          await ref.update({
                            'completed': updated.completed,
                            'status': updated.status,
                          });
                        }
                        
                        await TaskPrefsRepository().updateTask(updated);
                        setState(() {
                          final idx = _tasks.indexWhere((task) => task.id == t.id);
                          if (idx >= 0) _tasks[idx] = updated;
                        });
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}