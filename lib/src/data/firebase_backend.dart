import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../utils/language.dart';
import 'account.dart';
import 'cloud_data.dart';
import 'firebase_options.dart';

/// Phần chạy trên Firebase của app.
class Backend {
  const Backend(this.accounts, this.cloud);
  final AccountService accounts;
  final CloudStore cloud;
}

/// Đặt `--dart-define=FIREBASE_EMULATOR=true` để thử với Firebase giả lập trên
/// máy tính, không đụng tới dữ liệu thật.
const _useEmulator = bool.fromEnvironment('FIREBASE_EMULATOR');

/// Trả về null khi app chưa gắn dự án Firebase hoặc nền tảng chưa hỗ trợ.
Future<Backend?> connectFirebase() async {
  final options = _useEmulator
      ? const FirebaseOptions(
          apiKey: 'demo',
          appId: '1:1:android:1',
          messagingSenderId: '1',
          projectId: 'demo-weathered',
          authDomain: 'demo-weathered.firebaseapp.com',
        )
      : firebaseOptions;
  if (options == null) return null;
  await Firebase.initializeApp(options: options);
  final auth = FirebaseAuth.instance;
  final store = FirebaseFirestore.instance;
  if (_useEmulator) {
    await auth.useAuthEmulator('localhost', 9099);
    store.useFirestoreEmulator('localhost', 8080);
  }
  // Điện thoại tự giữ bản lưu để dùng khi mất mạng, web thì phải bật.
  if (kIsWeb) {
    store.settings = store.settings.copyWith(persistenceEnabled: true);
  }
  return Backend(FirebaseAccounts(auth), FirestoreCloud(store));
}

class FirebaseAccounts implements AccountService {
  FirebaseAccounts(this._auth);

  final FirebaseAuth _auth;
  Future<void>? _googleReady;

  @override
  Stream<Account?> get changes => _auth.authStateChanges().map(
    (user) => user == null
        ? null
        : Account(
            uid: user.uid,
            email: user.email ?? '',
            hasPassword: user.providerData.any(
              (info) => info.providerId == EmailAuthProvider.PROVIDER_ID,
            ),
          ),
  );

  @override
  Future<bool> signInWithGoogle() => _guard(() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    await _auth.signInWithCredential(await _googleCredential());
    return null;
  });

  Future<OAuthCredential> _googleCredential() async {
    await _prepareGoogle();
    final account = await GoogleSignIn.instance.authenticate();
    return GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
  }

  Future<void> _prepareGoogle() => _googleReady ??= GoogleSignIn.instance
      .initialize(serverClientId: googleServerClientId);

  @override
  Future<void> signInWithEmail(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> createWithEmail(String email, String password) => _guard(
    () =>
        _auth.createUserWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    // Thư viết bằng thứ tiếng đang chọn trong app.
    await _auth.setLanguageCode(language.name);
    await _auth.sendPasswordResetEmail(email: email);
    return null;
  });

  @override
  Future<bool> confirmIdentity({String? password}) => _guard(() async {
    final user = _auth.currentUser!;
    if (password != null) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } else if (kIsWeb) {
      await user.reauthenticateWithPopup(GoogleAuthProvider());
    } else {
      await user.reauthenticateWithCredential(await _googleCredential());
    }
    return null;
  });

  @override
  Future<void> signOut() => _guard(() async {
    await _auth.signOut();
    await _forgetGoogle();
    return null;
  });

  @override
  Future<void> delete() => _guard(() async {
    await _auth.currentUser!.delete();
    await _forgetGoogle();
    return null;
  });

  /// Để lần sau Google cho chọn lại tài khoản.
  Future<void> _forgetGoogle() async {
    if (kIsWeb || googleServerClientId.isEmpty) return;
    await _prepareGoogle();
    await GoogleSignIn.instance.signOut();
  }

  /// Trả về false nếu người dùng tự huỷ.
  static Future<bool> _guard(Future<Object?> Function() action) async {
    try {
      await action();
      return true;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      debugPrint('Google sign-in: $error');
      throw const AccountFailure(AccountProblem.other);
    } on FirebaseAuthException catch (error) {
      final problem = _problem(error.code);
      if (problem == null) return false;
      if (problem == AccountProblem.other) debugPrint('Firebase Auth: $error');
      throw AccountFailure(problem);
    }
  }

  static AccountProblem? _problem(String code) => switch (code) {
    'popup-closed-by-user' ||
    'cancelled-popup-request' ||
    'user-cancelled' => null,
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' ||
    'user-mismatch' => AccountProblem.wrongPassword,
    'email-already-in-use' ||
    'account-exists-with-different-credential' => AccountProblem.emailInUse,
    'weak-password' ||
    'password-does-not-meet-requirements' => AccountProblem.weakPassword,
    'invalid-email' || 'missing-email' => AccountProblem.badEmail,
    'network-request-failed' => AccountProblem.offline,
    'too-many-requests' => AccountProblem.tooMany,
    'user-disabled' => AccountProblem.disabled,
    'popup-blocked' => AccountProblem.popupBlocked,
    _ => AccountProblem.other,
  };
}

class FirestoreCloud implements CloudStore {
  FirestoreCloud(this._store);
  final FirebaseFirestore _store;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _store.collection('users').doc(uid);

  @override
  Future<CloudData?> load(String uid) async =>
      (await _doc(uid).get(const GetOptions(source: Source.server))).data();

  @override
  Stream<CloudData> watch(String uid) =>
      _doc(uid)
          .snapshots()
          .where((snapshot) => snapshot.exists)
          .map((snapshot) => snapshot.data()!);

  @override
  Future<void> save(String uid, CloudData changes) => _doc(uid).set({
    for (final MapEntry(:key, :value) in changes.entries)
      key: {
        for (final MapEntry(:key, :value) in (value! as Map).entries)
          key as String: value ?? FieldValue.delete(),
      },
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  @override
  Future<void> delete(String uid) => _doc(uid).delete();
}
