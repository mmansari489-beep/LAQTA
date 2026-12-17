/// Subscription tiers and the credit (نقاط) costs they share.
///
/// Billing is not wired yet — the active plan stays [free].
enum PlanTier {
  free,
  pro,
  premium,
  business;

  String get id => name;

  /// Credits granted at the start of each billing period.
  int get creditsPerPeriod => switch (this) {
    PlanTier.free => 15,
    PlanTier.pro => 300,
    PlanTier.premium => 1000,
    PlanTier.business => 3500,
  };

  int get monthlyPriceSar => switch (this) {
    PlanTier.free => 0,
    PlanTier.pro => 19,
    PlanTier.premium => 39,
    PlanTier.business => 99,
  };

  /// Yearly billing is 10 months' price («شهرين مجاناً»). Free stays 0.
  int get yearlyPriceSar => this == PlanTier.free ? 0 : monthlyPriceSar * 10;

  /// How many photo ads this period's credits roughly cover.
  int get photoAdsPerPeriod => creditsPerPeriod ~/ CreditCosts.photoAd;

  /// Free credits refresh every local day. Paid plans refresh every calendar month.
  CreditReset get reset =>
      this == PlanTier.free ? CreditReset.daily : CreditReset.monthly;

  static PlanTier fromId(String? id) {
    for (final t in PlanTier.values) {
      if (t.id == id) return t;
    }
    return PlanTier.free;
  }
}

enum CreditReset { daily, monthly }

/// How many points each action costs.
abstract final class CreditCosts {
  static const photoAd = 5;
  static const quickEdit = 2;
  static const backgroundRemoval = 5;
  static const videoCaptionsPerMinute = 15;
  static const saudiVoicePerMinute = 10;
  static const videoAi = 10;
  static const videoManual = 5;
}

/// One-off credit pack. Purchase is not wired yet (the button shows "soon").
abstract final class CreditTopUp {
  static const credits = 100;
  static const priceSar = 9;

  static int get photoAds => credits ~/ CreditCosts.photoAd;
}
