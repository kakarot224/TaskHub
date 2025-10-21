import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class UserRepository {
  final _firestore = FirebaseFirestore.instance;
  final _usersCollection = 'users';

  Future<AppUser> getOrCreateUser(String uid, String email) async {
    final docRef = _firestore.collection(_usersCollection).doc(uid);
    final doc = await docRef.get();

    if (doc.exists) {
      return AppUser.fromFirestore(doc);
    } else {
      final newUser = AppUser(uid: uid, email: email);
      await docRef.set(newUser.toFirestore());
      return newUser;
    }
  }

  Future<void> updateUser(AppUser user) async {
    await _firestore
        .collection(_usersCollection)
        .doc(user.uid)
        .set(user.toFirestore(), SetOptions(merge: true));
  }

  Future<List<AppUser>> getAllUsers() async {
    final query = await _firestore.collection(_usersCollection).get();
    return query.docs.map((d) => AppUser.fromFirestore(d)).toList();
  }
}
