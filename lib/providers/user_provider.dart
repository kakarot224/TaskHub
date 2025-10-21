import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../repositories/user_repository.dart';

// Provider basique pour l'auth user (déjà existant)
final authUserProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// Provider pour le repository (singleton)
final userRepositoryProvider = Provider<UserRepository>((ref) => UserRepository());

// Provider pour le profil complet (FutureProvider car async)
final appUserProvider = FutureProvider<AppUser?>((ref) async {
  final authUser = ref.watch(authUserProvider).value;
  if (authUser == null) return null;
  final repo = ref.read(userRepositoryProvider);
  return repo.getOrCreateUser(authUser.uid, authUser.email ?? '');
});