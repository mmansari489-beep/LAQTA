import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/firebase_options.dart';
import 'package:laqta/services/auth_service.dart';

/// Starts Firebase on web with the public project config.
/// Android and other platforms stay guest-only until google-services.json exists.
Future<bool> initFirebase() async {
  try {
    if (Firebase.apps.isEmpty) {
      if (kIsWeb) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.web);
      } else {
        await Firebase.initializeApp();
      }
    }
    if (kIsWeb) {
      try {
        await FirebaseAuth.instance.getRedirectResult();
      } on Object {
        // No pending Google redirect.
      }
    }
    return true;
  } on Object {
    return false;
  }
}

/// Firebase Auth: phone OTP, Google, and anonymous guests.
/// A guest (anonymous user) is LINKED to the phone/Google credential, so the
/// uid — and the server-side credits tied to it — stay the same.
class FirebaseAuthBackend implements AuthBackend {
  FirebaseAuthBackend({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  bool _googleReady = false;

  @override
  bool get available => true;

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  static AppUser? _map(User? u) => u == null
      ? null
      : AppUser(
          uid: u.uid,
          isAnonymous: u.isAnonymous,
          phone: u.phoneNumber,
          email: u.email,
          displayName: u.displayName,
        );

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      _auth.currentUser?.getIdToken(forceRefresh);

  @override
  Future<AppUser?> signInAnonymously() async =>
      _map((await _auth.signInAnonymously()).user);

  /// Link the guest when there is one; if that phone/Google account already
  /// exists, sign in to it instead (the guest's free credits stay behind).
  Future<AppUser> _signInOrLink(AuthCredential credential) async {
    try {
      final current = _auth.currentUser;
      final UserCredential result;
      if (current != null && current.isAnonymous) {
        try {
          result = await current.linkWithCredential(credential);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'credential-already-in-use' ||
              e.code == 'email-already-in-use' ||
              e.code == 'provider-already-linked') {
            final r = await _auth.signInWithCredential(
              e.credential ?? credential,
            );
            return _map(r.user)!;
          }
          rethrow;
        }
      } else {
        result = await _auth.signInWithCredential(credential);
      }
      return _map(result.user)!;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e.code));
    }
  }

  @override
  Future<PhoneStart> startPhone(String e164, {int? resendToken}) {
    final done = Completer<PhoneStart>();
    _auth
        .verifyPhoneNumber(
          phoneNumber: e164,
          forceResendingToken: resendToken,
          timeout: const Duration(seconds: 60),
          verificationCompleted: (credential) async {
            // Android read the SMS by itself.
            try {
              final u = await _signInOrLink(credential);
              if (!done.isCompleted) done.complete(PhoneStart(user: u));
            } on Object catch (e) {
              if (!done.isCompleted) done.completeError(e);
            }
          },
          verificationFailed: (e) {
            if (!done.isCompleted) {
              done.completeError(AuthFailure(_message(e.code)));
            }
          },
          codeSent: (id, token) {
            if (!done.isCompleted) {
              done.complete(PhoneStart(verificationId: id, resendToken: token));
            }
          },
          codeAutoRetrievalTimeout: (_) {},
        )
        .catchError((Object e) {
          if (!done.isCompleted) {
            done.completeError(const AuthFailure(AppStrings.errLogin));
          }
        });
    return done.future;
  }

  @override
  Future<AppUser> confirmPhone(String verificationId, String code) =>
      _signInOrLink(
        PhoneAuthProvider.credential(
          verificationId: verificationId,
          smsCode: code,
        ),
      );

  @override
  Future<AppUser> signInWithEmail(String email, String password) async {
    try {
      final current = _auth.currentUser;
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      if (current != null && current.isAnonymous) {
        return await _signInOrLink(credential);
      }
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _map(result.user)!;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e.code));
    }
  }

  @override
  Future<AppUser> signUpWithEmail(String email, String password) async {
    try {
      final current = _auth.currentUser;
      if (current != null && current.isAnonymous) {
        final linked = await current.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
        return _map(linked.user)!;
      }
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _map(result.user)!;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use' ||
          e.code == 'credential-already-in-use') {
        return await signInWithEmail(email, password);
      }
      throw AuthFailure(_message(e.code));
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e.code));
    }
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    if (kIsWeb) {
      try {
        final provider = GoogleAuthProvider();
        final current = _auth.currentUser;
        final UserCredential result;
        if (current != null && current.isAnonymous) {
          try {
            result = await current.linkWithPopup(provider);
          } on FirebaseAuthException catch (e) {
            if (e.code == 'credential-already-in-use' ||
                e.code == 'email-already-in-use') {
              return _map((await _auth.signInWithPopup(provider)).user)!;
            }
            if (e.code == 'popup-blocked') {
              await _auth.signInWithRedirect(provider);
              throw const AuthFailure(AppStrings.loginCancelled, cancelled: true);
            }
            rethrow;
          }
        } else {
          try {
            result = await _auth.signInWithPopup(provider);
          } on FirebaseAuthException catch (e) {
            if (e.code == 'popup-blocked') {
              await _auth.signInWithRedirect(provider);
              throw const AuthFailure(AppStrings.loginCancelled, cancelled: true);
            }
            rethrow;
          }
        }
        return _map(result.user)!;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') {
          throw const AuthFailure(AppStrings.loginCancelled, cancelled: true);
        }
        throw AuthFailure(_message(e.code));
      }
    }
    final google = GoogleSignIn.instance;
    try {
      if (!_googleReady) {
        // serverClientId comes from google-services.json (default_web_client_id).
        await google.initialize();
        _googleReady = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AuthFailure(AppStrings.errLogin);
      return await _signInOrLink(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure(AppStrings.loginCancelled, cancelled: true);
      }
      throw const AuthFailure(AppStrings.errLogin);
    }
  }

  @override
  Future<bool> deleteUser() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        await user.delete();
      } on Object {
        // e.g. requires-recent-login: our data is already deleted on the
        // server; just sign out so the session ends.
        await signOut();
        return false;
      }
    }
    await signOut();
    return true;
  }

  @override
  Future<void> signOut() async {
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } on Object {
        // not signed in with Google
      }
    }
    await _auth.signOut();
  }

  static String _message(String code) => switch (code) {
    'invalid-phone-number' => AppStrings.errPhoneInvalid,
    'invalid-verification-code' ||
    'invalid-verification-id' ||
    'session-expired' => AppStrings.errOtpInvalid,
    'too-many-requests' || 'quota-exceeded' => AppStrings.errLoginBusy,
    'network-request-failed' => AppStrings.errNetwork,
    'operation-not-allowed' => AppStrings.loginNotReady,
    'invalid-email' => 'اكتب بريد صحيح',
    'user-not-found' || 'wrong-password' || 'invalid-credential' =>
      'البريد أو كلمة المرور غير صحيحة',
    'weak-password' => 'كلمة المرور قصيرة، استخدم ٦ أحرف على الأقل',
    'email-already-in-use' => 'هذا البريد مسجّل، سجّل دخولك',
    _ => AppStrings.errLogin,
  };
}
