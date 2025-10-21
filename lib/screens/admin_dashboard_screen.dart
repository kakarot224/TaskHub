// lib/screens/admin_dashboard_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../repositories/user_repository.dart';
import '../models/user_model.dart';
import '../models/task_model.dart';
import '../main.dart'; // Pour accéder à flutterLocalNotificationsPlugin

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _userRepo = UserRepository();
  bool _loading = true;
  List<AppUser> _users = [];
  final Map<String, StreamSubscription<QuerySnapshot>> _userTaskSubscriptions = {};

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    for (var sub in _userTaskSubscriptions.values) {
      sub.cancel();
    }
    super.dispose();
  }

  /// 🔔 Affiche une notification locale
  void _showLocalNotification(String title, String body) {
    flutterLocalNotificationsPlugin.show(
      title.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_channel',
          'Tâches',
          channelDescription: 'Notifications des tâches',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
    );
  }

  Future<void> _loadUsers() async {
    setState(() => _loading = true);
    try {
      final users = await _userRepo.getAllUsers();
      setState(() => _users = users);
      for (var user in users) {
        _listenToUserTasks(user);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _listenToUserTasks(AppUser user) {
    final personalRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('tasks');

    _userTaskSubscriptions[user.uid]?.cancel();

    _userTaskSubscriptions[user.uid] = personalRef.snapshots().listen((snapshot) {
      for (var change in snapshot.docChanges) {
        final data = change.doc.data() as Map<String, dynamic>?;
        if (data == null) continue;

        final status = (data['status'] ?? '').toString().toLowerCase();
        if (change.type == DocumentChangeType.modified && status == 'terminé') {
          if (!mounted) return;
          final message =
              '✅ ${user.name.isNotEmpty ? user.name : user.email} a terminé "${data['title']}"';
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message), backgroundColor: Colors.green),
          );

          // 🔔 Notification locale
          _showLocalNotification('Tâche terminée', message);
        }
      }
    });
  }

  Future<void> _viewUserTasks(AppUser user) async {
    await showDialog(
      context: context,
      builder: (context) => StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('tasks')
            .orderBy('date', descending: false)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const AlertDialog(
              content: Center(child: CircularProgressIndicator()),
            );
          }

          final tasks = snapshot.data!.docs;

          return AlertDialog(
            title: Text(
              'Tâches de ${user.name.isNotEmpty ? user.name : user.email}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: tasks.isEmpty
                  ? const Text('Aucune tâche')
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: tasks.length,
                      itemBuilder: (context, index) {
                        final doc = tasks[index];
                        final taskData = doc.data() as Map<String, dynamic>;
                        final dueDate = (taskData['date'] as Timestamp?)?.toDate() ?? DateTime.now();
                        final dateText = dueDate.toLocal().toString().split(' ')[0];
                        final status = (taskData['status'] ?? 'à faire').toString().toLowerCase();
                        final color = _getStatusColor(status);

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            title: Text(taskData['title'] ?? ''),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if ((taskData['description'] ?? '').toString().isNotEmpty)
                                  Text(taskData['description']),
                                const SizedBox(height: 4),
                                Text('Date : $dateText', style: const TextStyle(fontSize: 12)),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Text('État : ', style: TextStyle(fontWeight: FontWeight.bold)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(color: color, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'Modifier') {
                                  _editTask(user.uid, doc.id, taskData);
                                } else if (value == 'Supprimer') {
                                  _deleteTask(user.uid, doc.id);
                                } else {
                                  _updateTaskStatus(user.uid, doc.id, value);
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(value: 'à faire', child: Text('🟠 À faire')),
                                const PopupMenuItem(value: 'en cours', child: Text('🟡 En cours')),
                                const PopupMenuItem(value: 'terminé', child: Text('🟢 Terminé')),
                                const PopupMenuDivider(),
                                const PopupMenuItem(value: 'Modifier', child: Text('✏️ Modifier')),
                                const PopupMenuItem(value: 'Supprimer', child: Text('🗑️ Supprimer')),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _addTaskToUser(user);
                },
                icon: const Icon(Icons.add),
                label: const Text('Ajouter une tâche'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _updateTaskStatus(String userId, String taskId, String newStatus) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('tasks')
          .doc(taskId)
          .update({'status': newStatus});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Statut mis à jour : $newStatus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'en cours':
        return Colors.orange;
      case 'terminé':
        return Colors.green;
      default:
        return Colors.blueGrey;
    }
  }

  Future<void> _editTask(String userId, String taskId, Map<String, dynamic> taskData) async {
    final titleController = TextEditingController(text: taskData['title'] ?? '');
    final descController = TextEditingController(text: taskData['description'] ?? '');
    DateTime dueDate = (taskData['date'] as Timestamp?)?.toDate() ?? DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Modifier la tâche'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Titre')),
              TextField(controller: descController, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('Date : ${dueDate.toLocal().toString().split(' ')[0]}'),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.calendar_today, color: Colors.blue),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: dueDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => dueDate = picked);
                    },
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enregistrer')),
          ],
        ),
      ),
    );

    if (result != true) return;

    try {
      final updateData = {
        'title': titleController.text.trim(),
        'description': descController.text.trim(),
        'date': Timestamp.fromDate(dueDate),
      };

      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('tasks')
          .doc(taskId)
          .update(updateData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tâche mise à jour')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  Future<void> _deleteTask(String userId, String taskId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer la tâche'),
        content: const Text('Voulez-vous vraiment supprimer cette tâche ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('tasks')
          .doc(taskId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tâche supprimée')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  Future<void> _addTaskToUser(AppUser user) async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    DateTime dueDate = DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Ajouter une tâche'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Titre')),
              TextField(controller: descController, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('Date : ${dueDate.toLocal().toString().split(' ')[0]}'),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.calendar_today, color: Colors.blue),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: dueDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => dueDate = picked);
                    },
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ajouter')),
          ],
        ),
      ),
    );

    if (result != true) return;

    try {
      final data = {
        'title': titleController.text.trim(),
        'description': descController.text.trim(),
        'status': 'à faire',
        'date': Timestamp.fromDate(dueDate),
      };

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('tasks')
          .add(data);

      if (mounted) {
        const snackMsg = 'Tâche ajoutée';
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(snackMsg)));

        // 🔔 Notification locale
        _showLocalNotification(
          'Nouvelle tâche',
          '${user.name.isNotEmpty ? user.name : user.email} a reçu une nouvelle tâche : ${titleController.text.trim()}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  Future<void> _deleteUser(AppUser user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Supprimer l’utilisateur'),
        content: Text('Voulez-vous vraiment supprimer ${user.name.isNotEmpty ? user.name : user.email} ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).delete();
      setState(() => _users.removeWhere((u) => u.uid == user.uid));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Utilisateur supprimé')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard Admin')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Utilisateurs inscrits',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _users.isEmpty
                        ? const Center(child: Text('Aucun utilisateur trouvé'))
                        : ListView.builder(
                            itemCount: _users.length,
                            itemBuilder: (context, index) {
                              final u = _users[index];
                              return Card(
                                child: ListTile(
                                  title: Text(u.name.isNotEmpty ? u.name : u.email),
                                  subtitle: Text('Email: ${u.email} • Rôle: ${u.role}'),
                                  trailing: Wrap(
                                    spacing: 8,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.list),
                                        tooltip: 'Voir tâches',
                                        onPressed: () => _viewUserTasks(u),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        tooltip: 'Supprimer utilisateur',
                                        onPressed: () => _deleteUser(u),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
