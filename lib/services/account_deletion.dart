import 'package:laqta/services/app_services.dart';

/// Account / data deletion (حسابي ← «حذف الحساب» / «حذف بياناتي»).
///
/// 1. If this device has a Firebase identity (signed in, or a guest with an
///    anonymous account), ask the server to delete its record with
///    `DELETE /v1/me`. If that fails, nothing local is touched and the error
///    is rethrown, so the user can retry.
/// 2. Clear local data: post history, shop profile, credits/plan.
/// 3. Delete the Firebase user itself (best effort) and end the session.
Future<void> deleteAccountAndData(AppServices s) async {
  if (s.auth.user != null) {
    await s.account.deleteMe();
  }
  await s.history.clear();
  await s.profile.clear();
  await s.credits.resetAll();
  await s.auth.deleteIdentity();
}
