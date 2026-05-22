import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseReference _db = FirebaseDatabase.instanceFor(
    app: FirebaseDatabase.instance.app,
    databaseURL: 'https://mubs-noticeboard-default-rtdb.firebaseio.com',
  ).ref();

  Stream<User?> get authState => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signIn(String email, String password) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> signUp(String email, String password, String role) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    await _db.child('users').child(cred.user!.uid).set({'email': email, 'role': role});
    return cred;
  }

  Future<void> signOut() => _auth.signOut();

  Future<String?> getUserRole(String uid) async {
    final snap = await _db.child('users').child(uid).child('role').get();
    if (snap.exists) return snap.value as String;
    return null;
  }
}
