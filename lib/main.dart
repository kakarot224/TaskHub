import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'repositories/task_prefs_repository.dart';
import 'repositories/task_sync_service.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';

/// 🔔 Instance globale pour les notifications locales
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

/// 🧠 Handler pour les messages reçus en background
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('📩 Message en background reçu: ${message.messageId}');
}

/// 🚀 Point d’entrée principal
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 🔔 Configuration Firebase Cloud Messaging
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // 🔧 Configuration des notifications locales (Android)
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings =
      InitializationSettings(android: initializationSettingsAndroid);

  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // ✅ Demande la permission pour recevoir les notifications
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  NotificationSettings settings = await messaging.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  print('🔐 Permission notification: ${settings.authorizationStatus}');

  // 🔔 Recevoir les notifications en foreground
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null) {
      flutterLocalNotificationsPlugin.show(
        notification.hashCode,
        notification.title,
        notification.body,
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
  });

  // 🔄 Synchronisation automatique quand la connexion change
  Connectivity().onConnectivityChanged.listen((result) async {
    if (result != ConnectivityResult.none) {
      final userId = await _getCurrentUserId();
      final workspaceId = await _getCurrentWorkspaceId();

      if (userId != null && workspaceId != null) {
        final syncService = TaskSyncService(
          firestore: FirebaseFirestore.instance,
          userId: userId,
          workspaceId: workspaceId,
          localRepository: TaskPrefsRepository(),
        );
        await syncService.syncLocalToFirestore();
        await syncService.syncFirestoreToLocal();
      }
    }
  });

  runApp(const ProviderScope(child: MyApp()));
}

/// 🧩 Récupère le userId depuis SharedPreferences
Future<String?> _getCurrentUserId() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('userId');
}

/// 🧩 Récupère le workspaceId depuis SharedPreferences
Future<String?> _getCurrentWorkspaceId() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('workspaceId');
}

/// 🌍 Application principale
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const WelcomeScreen(), // ✅ Page initiale constante
      routes: {
        '/home': (context) => const HomeScreen(),
        '/auth': (context) => const AuthScreen(),
        '/welcome': (context) => const WelcomeScreen(),
      },
    );
  }
}
