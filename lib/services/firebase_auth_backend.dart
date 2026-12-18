import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/services/auth_service.dart';

/// Starts Firebase if `android/app/google-services.json` was built in.
/// Without it (today) this returns false and the app runs guest-only.
Future<bool> initFirebase() async {
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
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
  Future<AppUser> signInWithGoogle() async {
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
    _ => AppStrings.errLogin,
  };
}
