import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The signed-in person, as far as the app cares.
@immutable
class AppUser {
  const AppUser({
    required this.uid,
    this.isAnonymous = false,
    this.phone,
    this.email,
    this.displayName,
  });

  final String uid;
  final bool isAnonymous;
  final String? phone;
  final String? email;
  final String? displayName;

  /// Short label for حسابي: name, then phone, then email.
  String get label =>
      [
        displayName,
        phone,
        email,
      ].firstWhere((e) => e != null && e.isNotEmpty, orElse: () => '') ??
      '';
}

/// Error already phrased for the user (Saudi Arabic).
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.cancelled = false});
  final String message;

  /// The user closed the Google sheet — not worth a red error.
  final bool cancelled;
  @override
  String toString() => message;
}

/// Result of sending an SMS code. Android can verify on its own
/// (auto-retrieval), then [user] is set and there is nothing to type.
class PhoneStart {
  const PhoneStart({this.verificationId, this.resendToken, this.user});
  final String? verificationId;
  final int? resendToken;
  final AppUser? user;
}

/// What the login screen needs from an identity provider. Firebase in the
/// real app ([FirebaseAuthBackend]); fakes in tests; [NoAuthBackend] when
/// Firebase isn't configured yet (no google-services.json).
abstract class AuthBackend {
  bool get available;
  AppUser? get currentUser;
  Future<String?> idToken({bool forceRefresh = false});

  /// Firebase anonymous user for guests, so the server can count their
  /// free credits and the account can be linked later. Best effort.
  Future<AppUser?> signInAnonymously();

  /// Sends the SMS. [e164] like +9665XXXXXXXX.
  Future<PhoneStart> startPhone(String e164, {int? resendToken});

  /// Signs in (or links the guest) with the typed SMS code.
  Future<AppUser> confirmPhone(String verificationId, String code);

  /// Google account picker; links the guest when there is one.
  Future<AppUser> signInWithGoogle();

  Future<AppUser> signInWithEmail(String email, String password);
  Future<AppUser> signUpWithEmail(String email, String password);
  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  /// Deletes the identity (Firebase user) itself, then signs out.
  /// Best effort: returns false when it could not be deleted.
  Future<bool> deleteUser();
}

/// Firebase not set up: guest only, login buttons explain why.
class NoAuthBackend implements AuthBackend {
  const NoAuthBackend();
  @override
  bool get available => false;
  @override
  AppUser? get currentUser => null;
  @override
  Future<String?> idToken({bool forceRefresh = false}) async => null;
  @override
  Future<AppUser?> signInAnonymously() async => null;
  @override
  Future<PhoneStart> startPhone(String e164, {int? resendToken}) =>
      Future.error(const AuthFailure(AppStrings.loginNotReady));
  @override
  Future<AppUser> confirmPhone(String verificationId, String code) =>
      Future.error(const AuthFailure(AppStrings.loginNotReady));
  @override
  Future<AppUser> signInWithGoogle() =>
      Future.error(const AuthFailure(AppStrings.loginNotReady));
  @override
  Future<AppUser> signInWithEmail(String email, String password) =>
      Future.error(const AuthFailure(AppStrings.loginNotReady));
  @override
  Future<AppUser> signUpWithEmail(String email, String password) =>
      Future.error(const AuthFailure(AppStrings.loginNotReady));
  @override
  Future<void> sendPasswordReset(String email) =>
      Future.error(const AuthFailure(AppStrings.loginNotReady));
  @override
  Future<void> signOut() async {}
  @override
  Future<bool> deleteUser() async => true;
}

enum AuthStatus { signedOut, guest, signedIn }

/// Login state for the whole app.
///  - signedOut: show the login screen (after onboarding).
///  - guest: «جرّب بدون حساب» — local free credits (and a Firebase anonymous
///    user when Firebase is set up, so signing in later LINKS the same account).
///  - signedIn: phone or Google.
class AuthService extends ChangeNotifier {
  AuthService(this._prefs, {this.backend = const NoAuthBackend()});

  static const _guestKey = 'auth_guest';

  final SharedPreferences _prefs;
  final AuthBackend backend;

  bool get available => backend.available;
  AppUser? get user => backend.currentUser;

  AuthStatus get status {
    final u = user;
    if (u != null && !u.isAnonymous) return AuthStatus.signedIn;
    if (u != null || (_prefs.getBool(_guestKey) ?? false)) {
      return AuthStatus.guest;
    }
    return AuthStatus.signedOut;
  }

  bool get needsLogin => status == AuthStatus.signedOut;
  bool get isSignedIn => status == AuthStatus.signedIn;
  bool get isGuest => status == AuthStatus.guest;

  /// Bearer token for the proxy (null for local-only guests / no Firebase).
  Future<String?> idToken({bool forceRefresh = false}) async {
    if (user == null) return null;
    try {
      return await backend.idToken(forceRefresh: forceRefresh);
    } on Object {
      return null;
    }
  }

  Future<void> continueAsGuest() async {
    await _prefs.setBool(_guestKey, true);
    if (backend.available && user == null) {
      try {
        await backend.signInAnonymously();
      } on Object {
        // Offline or anonymous auth disabled: stay a local-only guest.
      }
    }
    notifyListeners();
  }

  Future<PhoneStart> startPhone(String input, {int? resendToken}) async {
    final e164 = normalizeSaudiPhone(input);
    if (e164 == null) throw const AuthFailure(AppStrings.errPhoneInvalid);
    final start = await backend.startPhone(e164, resendToken: resendToken);
    if (start.user != null) await _signedIn();
    return start;
  }

  Future<AppUser> confirmPhone(String verificationId, String code) async {
    final clean = code.replaceAll(RegExp(r'\D'), '');
    if (clean.length != 6) throw const AuthFailure(AppStrings.errOtpInvalid);
    final u = await backend.confirmPhone(verificationId, clean);
    await _signedIn();
    return u;
  }

  Future<AppUser> signInWithGoogle() async {
    final u = await backend.signInWithGoogle();
    await _signedIn();
    return u;
  }

  Future<AppUser> signInWithEmail(String email, String password) async {
    final clean = email.trim();
    if (!clean.contains('@') || password.length < 6) {
      throw const AuthFailure('اكتب البريد وكلمة مرور من ٦ أحرف على الأقل');
    }
    final u = await backend.signInWithEmail(clean, password);
    await _signedIn();
    return u;
  }

  Future<AppUser> signUpWithEmail(String email, String password) async {
    final clean = email.trim();
    if (!clean.contains('@') || password.length < 6) {
      throw const AuthFailure('اكتب البريد وكلمة مرور من ٦ أحرف على الأقل');
    }
    final u = await backend.signUpWithEmail(clean, password);
    await _signedIn();
    return u;
  }

  Future<void> sendPasswordReset(String email) async {
    final clean = email.trim();
    if (!clean.contains('@')) {
      throw const AuthFailure('اكتب بريد صحيح');
    }
    await backend.sendPasswordReset(clean);
  }

  Future<void> _signedIn() async {
    await _prefs.setBool(_guestKey, false);
    notifyListeners();
  }

  /// After server + local data are gone: remove the Firebase user
  /// (anonymous guests too), falling back to a plain sign-out.
  Future<void> deleteIdentity() async {
    var ok = false;
    try {
      ok = await backend.deleteUser();
    } on Object {
      ok = false;
    }
    if (!ok) {
      try {
        await backend.signOut();
      } on Object {
        // ignore
      }
    }
    await _prefs.setBool(_guestKey, false);
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await backend.signOut();
    } on Object {
      // Ignore: we still forget the local session.
    }
    await _prefs.setBool(_guestKey, false);
    notifyListeners();
  }
}

/// Saudi mobile to E.164: 05XXXXXXXX / 5XXXXXXXX / 9665… / +9665… → +9665XXXXXXXX.
/// Other countries are accepted when typed with + and 8–15 digits.
String? normalizeSaudiPhone(String input) {
  var s = input.trim().replaceAll(RegExp(r'[\s\-()]'), '');
  // Arabic-Indic digits → ASCII.
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  s = s.split('').map((c) {
    final i = arabic.indexOf(c);
    return i >= 0 ? '$i' : c;
  }).join();
  if (s.startsWith('00')) s = '+${s.substring(2)}';
  if (s.startsWith('+')) {
    final digits = s.substring(1);
    if (!RegExp(r'^\d{8,15}$').hasMatch(digits)) return null;
    if (digits.startsWith('966')) {
      return RegExp(r'^9665\d{8}$').hasMatch(digits) ? '+$digits' : null;
    }
    return '+$digits';
  }
  if (RegExp(r'^9665\d{8}$').hasMatch(s)) return '+$s';
  if (RegExp(r'^05\d{8}$').hasMatch(s)) return '+966${s.substring(1)}';
  if (RegExp(r'^5\d{8}$').hasMatch(s)) return '+966$s';
  return null;
}
