import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// main.dart で Firebase.initializeApp の後に一度だけ呼ぶ
  /// Web では google_sign_in を使わず Firebase Auth のポップアップを使うため不要
  static Future<void> initialize() async {
    if (kIsWeb) return;
    await GoogleSignIn.instance.initialize();
  }

  Future<User?> signInWithGoogle() async {
    if (kIsWeb) return _signInWithGooglePopup();
    try {
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await _auth.signInWithCredential(credential);
      return userCredential.user;
    } on GoogleSignInException catch (e) {
      // キャンセルは null を返す（エラー扱いしない）
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// Web 用: google_sign_in v7 の authenticate() は Web 非対応のため
  /// Firebase Auth のポップアップでサインインする（同じ Google アカウントなら uid は iOS と同一）
  Future<User?> _signInWithGooglePopup() async {
    try {
      final userCredential = await _auth.signInWithPopup(GoogleAuthProvider());
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      // ユーザーがポップアップを閉じた場合は null を返す（エラー扱いしない）
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return null;
      }
      rethrow;
    }
  }

  Future<User?> signInAnonymously() async {
    final userCredential = await _auth.signInAnonymously();
    return userCredential.user;
  }

  Future<void> signOut() async {
    if (!kIsWeb) await GoogleSignIn.instance.signOut();
    await _auth.signOut();
  }
}
