// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/intl.dart';

import '../main.dart';
import '../repositories/local_user_prefs_repository.dart';
import '../repositories/user_repository.dart';
import '../repositories/task_prefs_repository.dart';
import '../repositories/workspace_repository.dart';
import '../repositories/task_sync_service.dart';
import '../models/local_user_model.dart';
import '../models/workspace_model.dart';
import '../models/task_model.dart';
import '../services/google_sign_in_service.dart';
import 'profile_screen.dart';
import 'workspace_list_screen.dart';
import 'admin_dashboard_screen.dart';

const Duration reminderBefore = Duration(days: 1);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _localUser;
  bool _loading = true;
  bool _syncing = false;
  bool _isOnline = true;
  StreamSubscription<dynamic>? _connectivitySub;
  StreamSubscription<QuerySnapshot>? _tasksSub;
  List<Workspace> _workspaces = [];

  int _completedTasks = 0;
  int _inProgressTasks = 0;
  int _overdueTasks = 0;

  final DateFormat _dateFormat = DateFormat.yMMMMd().add_Hm();

  List<Task> _notifications = [];
  List<Task> _reminders = [];

  Timer? _autoSyncTimer;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
    
    tz.initializeTimeZones();
    _initConnectivity();
    _loadLocalUser().then((_) async {
      await _scheduleAllTaskReminders();
      _listenForTaskChanges();
      await _updateStatsFromLocalTasks();
      _updateNotificationLists();
    });
    _loadWorkspaces();
    _setupFCM();

    _autoSyncTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      if (_isOnline && !_syncing) {
        _handleSync();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _connectivitySub?.cancel();
    _tasksSub?.cancel();
    _autoSyncTimer?.cancel();
    super.dispose();
  }

  Future<void> _initConnectivity() async {
    try {
      final result = await Connectivity().checkConnectivity();
      _isOnline = result != ConnectivityResult.none;
    } catch (_) {
      _isOnline = true;
    }

    _connectivitySub = Connectivity().onConnectivityChanged.listen((event) {
      ConnectivityResult result;
      if (kIsWeb && event is List<ConnectivityResult>) {
        result = event.isNotEmpty ? event.first : ConnectivityResult.none;
      } else {
        result = event as ConnectivityResult;
      }
      if (mounted) {
        setState(() => _isOnline = result != ConnectivityResult.none);
      }
    });
  }

  Future<void> _loadLocalUser() async {
    final prefs = LocalUserPrefsRepository();
    
    final firebaseUser = FirebaseAuth.instance.currentUser;
    
    if (firebaseUser == null) {
      await prefs.clearUser();
      if (mounted) {
        setState(() {
          _localUser = null;
          _loading = false;
        });
      }
      return;
    }

    var user = await prefs.getUser();

    if (user != null && user.uid != firebaseUser.uid) {
      await prefs.clearUser();
      user = null;
    }

    if ((user == null) || (user.name.isEmpty) || (user.uid != firebaseUser.uid)) {
      final userRepo = UserRepository();
      try {
        final appUser = await userRepo.getOrCreateUser(
          firebaseUser.uid,
          firebaseUser.email ?? '',
        );
        final local = LocalUser(
          uid: appUser.uid,
          email: appUser.email,
          password: '',
          name: appUser.name,
          role: appUser.role,
        );
        await prefs.saveUser(local);
        user = local;
      } catch (e) {
        print('Erreur chargement utilisateur : $e');
      }
    }

    if (mounted) {
      setState(() {
        _localUser = user == null
            ? null
            : {
                'uid': user.uid,
                'email': user.email,
                'password': user.password,
                'name': user.name,
                'role': user.role,
              };
        _loading = false;
      });
    }
  }

  Future<void> _loadWorkspaces() async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return;
    try {
      final list = await WorkspaceRepository().getUserWorkspaces(firebaseUser.uid);
      if (mounted) setState(() => _workspaces = list);
    } catch (_) {}
  }

  Future<void> _handleSync() async {
    if (_syncing || _localUser == null || !_isOnline) return;
    if (!mounted) return;
    
    setState(() => _syncing = true);
    
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) throw Exception('Utilisateur Firebase non authentifié.');

      final userId = _localUser!['uid'] as String;
      final prefs = TaskPrefsRepository();

      await _loadWorkspaces();

      if (_workspaces.isEmpty) {
        throw Exception('Aucun workspace trouvé. Créez-en un d\'abord.');
      }

      for (var workspace in _workspaces) {
        final syncService = TaskSyncService(
          firestore: FirebaseFirestore.instance,
          userId: userId,
          workspaceId: workspace.id,
          localRepository: prefs,
        );

        await syncService.syncLocalToFirestore();
        await syncService.syncFirestoreToLocal();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Synchronisation réussie !'),
              ],
            ),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }

      await _scheduleAllTaskReminders();
      await _updateStatsFromLocalTasks();
      _updateNotificationLists();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _setupFCM() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      const AndroidInitializationSettings initAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      final InitializationSettings settings = InitializationSettings(android: initAndroid);

      await flutterLocalNotificationsPlugin.initialize(settings);

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (message.notification != null) {
          final title = message.notification!.title ?? 'Nouvelle notification';
          final body = message.notification!.body ?? '';
          _showImmediateLocalNotification(title, body);
        }
      });
    } catch (e) {
      print('Erreur initialisation FCM : $e');
    }
  }

  Future<void> _showImmediateLocalNotification(String title, String body) async {
    try {
      const android = AndroidNotificationDetails(
        'task_channel',
        'Task Notifications',
        channelDescription: 'Notifications de tâches',
        importance: Importance.max,
        priority: Priority.high,
      );
      await flutterLocalNotificationsPlugin.show(
        title.hashCode ^ body.hashCode,
        title,
        body,
        const NotificationDetails(android: android),
      );
    } catch (e) {
      print('Erreur affichage notification : $e');
    }
  }

  int _notificationIdForTask(String taskId) => taskId.hashCode & 0x7FFFFFFF;

  Future<void> _scheduleTaskReminder(Task task) async {
    try {
      if (task.dueDate == null) return;
      final remindAt = task.dueDate!.subtract(const Duration(hours: 24));
      if (remindAt.isBefore(DateTime.now())) return;

      final scheduled = tz.TZDateTime.from(remindAt, tz.local);
      final body = 'Il reste 24h pour finir la tâche "${task.title}"';

      const android = AndroidNotificationDetails(
        'workspace_reminders',
        'Rappels Workspace',
        channelDescription: 'Rappels pour toutes les tâches du workspace',
        importance: Importance.high,
        priority: Priority.high,
      );

      await flutterLocalNotificationsPlugin.zonedSchedule(
        _notificationIdForTask(task.id),
        'Rappel tâche',
        body,
        scheduled,
        const NotificationDetails(android: android),
        androidAllowWhileIdle: true,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      print('Erreur planification rappel : $e');
    }
  }

  Future<void> _cancelTaskReminder(Task task) async {
    try {
      await flutterLocalNotificationsPlugin.cancel(_notificationIdForTask(task.id));
    } catch (e) {
      print('Erreur annulation rappel : $e');
    }
  }

  Future<void> _scheduleAllTaskReminders() async {
    try {
      final prefs = TaskPrefsRepository();
      final tasks = await prefs.getAllTasks();
      for (var task in tasks) {
        await _scheduleTaskReminder(task);
      }
    } catch (e) {
      print('Erreur planification rappels : $e');
    }
  }

  void _listenForTaskChanges() {
    final userId = _localUser?['uid'] as String?;
    if (userId == null) return;

    _tasksSub?.cancel();

    if (_workspaces.isEmpty) return;

    for (var workspace in _workspaces) {
      FirebaseFirestore.instance
          .collection('workspaces')
          .doc(workspace.id)
          .collection('tasks')
          .snapshots()
          .listen((snapshot) async {
        if (!mounted) return;
        
        await _updateStatsFromLocalTasks();
        _updateNotificationLists();

        for (var change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;

          final task = Task.fromMap(data, fallbackId: change.doc.id);

          if (!task.assignedTo.contains(userId)) continue;

          if (change.type == DocumentChangeType.added) {
            await _showWorkspaceNotification(
                task.workspaceId,
                'Nouvelle tâche ajoutée',
                'La tâche "${task.title}" a été ajoutée dans votre workspace.');
            await _scheduleTaskReminder(task);
          }

          if (change.type == DocumentChangeType.modified) {
            await _cancelTaskReminder(task);
            await _scheduleTaskReminder(task);
          }

          if (change.type == DocumentChangeType.removed) {
            await _cancelTaskReminder(task);
          }
        }
      });
    }
  }

  Future<void> _showWorkspaceNotification(String workspaceId, String title, String body) async {
    try {
      const android = AndroidNotificationDetails(
        'workspace_notifications',
        'Notifications Workspace',
        channelDescription: 'Notifications pour toutes les tâches du workspace',
        importance: Importance.max,
        priority: Priority.high,
      );
      await flutterLocalNotificationsPlugin.show(
        title.hashCode ^ body.hashCode,
        title,
        body,
        const NotificationDetails(android: android),
      );
    } catch (e) {
      print('Erreur notification workspace : $e');
    }
  }

  Future<void> _updateStatsFromLocalTasks() async {
    final prefs = TaskPrefsRepository();
    final tasks = await prefs.getAllTasks();

    int completed = 0;
    int inProgress = 0;
    int overdue = 0;
    final now = DateTime.now();

    for (var task in tasks) {
      if (task.completed) {
        completed++;
      } else if (task.dueDate != null && task.dueDate!.isBefore(now)) {
        overdue++;
      } else {
        inProgress++;
      }
    }

    if (mounted) {
      setState(() {
        _completedTasks = completed;
        _inProgressTasks = inProgress;
        _overdueTasks = overdue;
      });
    }
  }

  Future<void> _updateNotificationLists() async {
    final prefs = TaskPrefsRepository();
    final tasks = await prefs.getAllTasks();
    final now = DateTime.now();

    if (mounted) {
      setState(() {
        _notifications = tasks;
        _reminders = tasks
            .where((t) => t.dueDate != null && 
                         t.dueDate!.isAfter(now) && 
                         t.dueDate!.isBefore(now.add(reminderBefore)))
            .toList();
      });
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 12),
            Text('Déconnexion', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler', style: TextStyle(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: Text('Déconnexion', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        _connectivitySub?.cancel();
        _tasksSub?.cancel();
        _autoSyncTimer?.cancel();
        
        try {
          await flutterLocalNotificationsPlugin.cancelAll();
        } catch (e) {
          print('Erreur annulation notifications : $e');
        }
        
        try {
          final prefs = LocalUserPrefsRepository();
          await prefs.clearUser();
        } catch (e) {
          print('Erreur suppression données locales : $e');
        }
        
        await GoogleSignInService.signOut();
        await FirebaseAuth.instance.signOut();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 12),
                  Text('Déconnexion réussie'),
                ],
              ),
              backgroundColor: Color(0xFF10B981),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              duration: Duration(milliseconds: 800),
            ),
          );

          await Future.delayed(Duration(milliseconds: 300));
          
          if (mounted) {
            Navigator.of(context).pushNamedAndRemoveUntil(
              '/auth',
              (route) => false,
            );
          }
        }
      } catch (e) {
        print('Erreur déconnexion complète : $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.error, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(child: Text('Erreur: ${e.toString()}')),
                ],
              ),
              backgroundColor: Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
          
          await Future.delayed(Duration(milliseconds: 500));
          if (mounted) {
            Navigator.of(context).pushNamedAndRemoveUntil('/auth', (route) => false);
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _localUser?['role'] == 'admin';
    final userUid = _localUser?['uid'] ?? '';

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1E3A8A),
              Color(0xFFF3F4F6),
            ],
            stops: [0.0, 0.3],
          ),
        ),
        child: SafeArea(
          child: _loading
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Column(
                  children: [
                    _buildHeader(),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            if (!_isOnline) _buildOfflineBanner(),
                            SizedBox(height: 20),
                            _buildWelcomeCard(),
                            SizedBox(height: 20),
                            _buildStatsCards(),
                            SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(isAdmin, userUid),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'TaskHub',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          Row(
            children: [
              _buildIconButton(
                icon: Icons.notifications_rounded,
                count: _notifications.length,
                onTap: () => _showTaskListDialog('Notifications', _notifications, isReminder: false),
              ),
              SizedBox(width: 12),
              _buildIconButton(
                icon: Icons.access_time_rounded,
                count: _reminders.length,
                onTap: () => _showTaskListDialog('Rappels', _reminders, isReminder: true),
                badgeColor: Color(0xFFF59E0B),
              ),
              SizedBox(width: 12),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required int count,
    required VoidCallback onTap,
    Color? badgeColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            if (count > 0)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: badgeColor ?? Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color(0xFFEF4444),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: Colors.white),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Mode hors ligne',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.white.withOpacity(0.9)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bienvenue,',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            _localUser?['name'] ?? 'Utilisateur',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E3A8A),
            ),
          ),
          SizedBox(height: 8),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Color(0xFF8B5CF6).withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Rôle: ${_localUser?['role']}',
              style: TextStyle(
                color: Color(0xFF8B5CF6),
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCards() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              'Terminées',
              _completedTasks,
              Color(0xFF10B981),
              Icons.check_circle_rounded,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              'En cours',
              _inProgressTasks,
              Color(0xFFF59E0B),
              Icons.pending_rounded,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              'En retard',
              _overdueTasks,
              Color(0xFFEF4444),
              Icons.warning_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, int value, Color color, IconData icon) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          SizedBox(height: 12),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1F2937),
            ),
          ),
          SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar(bool isAdmin, String userUid) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNavButton(
                icon: Icons.workspace_premium_rounded,
                label: 'Workspace',
                color: Color(0xFF10B981),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WorkspaceListScreen(
                      workspaces: _workspaces,
                      localUserUid: userUid,
                      onWorkspaceDeleted: _loadWorkspaces,
                    ),
                  ),
                ).then((_) => _loadWorkspaces()),
              ),
              _buildNavButton(
                icon: Icons.person_rounded,
                label: 'Profil',
                color: Color(0xFF3B82F6),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                ).then((_) => _loadLocalUser()),
              ),
              _buildNavButton(
                icon: Icons.logout_rounded,
                label: 'Déconnexion',
                color: Color(0xFFEF4444),
                onTap: _handleLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }

  void _showTaskListDialog(String title, List<Task> tasks, {required bool isReminder}) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: tasks.isEmpty
              ? Text('Aucune tâche.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: tasks.length,
                  itemBuilder: (_, index) {
                    final task = tasks[index];
                    final subtitle = isReminder && task.dueDate != null
                        ? 'Échéance: ${task.dueDate!.toLocal()}'
                        : task.description;
                    return ListTile(
                      title: Text(task.title),
                      subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
                      trailing: task.completed
                          ? Icon(Icons.check_circle, color: Color(0xFF10B981))
                          : null,
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }
}
