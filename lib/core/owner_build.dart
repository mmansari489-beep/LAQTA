import 'package:laqta/features/plans/plan_tier.dart';

/// Compile-time switch for a private owner test build.
///
/// Public builds leave this off (`false`). Nothing here is a password, and
/// the public site is not given a route or a key that turns it on.
abstract final class OwnerBuild {
  static const enabled = bool.fromEnvironment(
    'LAQTA_OWNER',
    defaultValue: false,
  );

  /// Highest plan that is actually offered (Premium). Business stays hidden.
  static const plan = PlanTier.premium;

  /// Enough points to try photo ads, quick edits, and both video edits.
  static const testPoints = 3500;
}
