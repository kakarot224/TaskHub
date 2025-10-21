import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class GoogleSignInService {
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email'],
    forceCodeForRefreshToken: true,
  );

  /// ✅ CRÉATION DE COMPTE - Force le choix du compte à chaque fois
  static Future<UserCredential?> createAccountWithGoogle() async {
    final FirebaseAuth auth = FirebaseAuth.instance;

    try {
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.setCustomParameters({
          'prompt': 'select_account', // Force le sélecteur de compte
        });
        return await auth.signInWithPopup(googleProvider);
      } else {
        // ✅ DÉCONNECTE COMPLÈTEMENT avant de commencer
        await _googleSignIn.signOut();
        await auth.signOut();
        
        // ✅ FORCE LE CHOIX DU COMPTE
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        return await auth.signInWithCredential(credential);
      }
    } catch (e) {
      print('Erreur création Google : $e');
      return null;
    }
  }

  /// ✅ CONNEXION - Force également le choix du compte
  static Future<UserCredential?> signInWithGoogle() async {
    final FirebaseAuth auth = FirebaseAuth.instance;

    try {
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.setCustomParameters({
          'prompt': 'select_account', // Force le sélecteur de compte
        });
        return await auth.signInWithPopup(googleProvider);
      } else {
        // ✅ DÉCONNECTE COMPLÈTEMENT avant de commencer
        await _googleSignIn.signOut();
        await auth.signOut();
        
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        return await auth.signInWithCredential(credential);
      }
    } catch (e) {
      print('Erreur connexion Google : $e');
      return null;
    }
  }

  /// ✅ DÉCONNEXION COMPLÈTE
  static Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
      if (!kIsWeb) {
        await _googleSignIn.disconnect(); // ✅ Utilise disconnect() au lieu de signOut()
        await _googleSignIn.signOut();
      }
    } catch (e) {
      print('Erreur déconnexion : $e');
    }
  }

  static Future<bool> isSignedIn() async {
    return FirebaseAuth.instance.currentUser != null;
  }
}