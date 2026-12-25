import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:laqta/core/owner_build.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Credit (نقاط) balance, counted ON THE DEVICE against the active [PlanTier].
///
/// Until billing ships, the active plan is always [PlanTier.free]
/// (15 credits / month). [setPlan] exists so a future Play Billing hook can
/// switch the allotment. Paid plans reset at the start of each calendar month;
/// the free plan resets at the start of each local day.
///
/// Two modes:
///  - **Local** (guests without Firebase, or a proxy in dev mode): counted here;
///    clearing app data resets it.
///  - **Server** ([serverManaged]): after sign-in the proxy owns plan + balance
///    (`GET /v1/me`, and every AI reply carries `credits`). The server already
///    deducted, so [consume] is a no-op and we only mirror its numbers.
/// Quick edits cost [CreditCosts.quickEdit] and must call [consume] after success.
class CreditService extends ChangeNotifier {
  CreditService(this._prefs, {DateTime Function()? clock, PlanTier? plan})
    : _clock = clock ?? DateTime.now,
      _forcedPlan = plan;

  static const _balanceKey = 'credit_balance';
  static const _periodKey = 'credit_period';
  static const _planKey = 'plan_tier';
  static const _serverKey = 'server_credits';

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  /// Optional override (tests). When null, the persisted (or default free) plan is used.
  final PlanTier? _forcedPlan;

  PlanTier get plan {
    final server = _server;
    if (server != null) return PlanTier.fromId(server['plan'] as String?);
    if (OwnerBuild.enabled) return OwnerBuild.plan;
    return _forcedPlan ?? PlanTier.fromId(_prefs.getString(_planKey));
  }

  /// Last `/v1/me` (or reply `credits`) from the proxy, when it owns the ledger.
  Map<String, dynamic>? get _server {
    final raw = _prefs.getString(_serverKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on Object {
      return null;
    }
  }

  bool get serverManaged => _server != null;

  /// When the server allowance refills (server mode only).
  DateTime? get resetAt {
    final s = _server?['resetAt'];
    return s is String ? DateTime.tryParse(s)?.toLocal() : null;
  }

  /// Mirror the server's numbers (`plan`, `balance`, `resetAt`).
  Future<void> applyServer(Map<String, dynamic> me) async {
    final balance = me['balance'];
    if (balance is! num) return;
    await _prefs.setString(
      _serverKey,
      jsonEncode({
        'plan': PlanTier.fromId(me['plan'] as String?).id,
        'balance': balance.toInt(),
        'resetAt': me['resetAt'],
      }),
    );
    notifyListeners();
  }

  /// Back to local counting (sign-out, or the proxy has no ledger).
  Future<void> clearServer() async {
    if (_prefs.getString(_serverKey) == null) return;
    await _prefs.remove(_serverKey);
    notifyListeners();
  }

  String get _periodId {
    final n = _clock();
    if (plan.reset == CreditReset.daily) {
      return '${n.year}-${n.month}-${n.day}';
    }
    return '${n.year}-${n.month}';
  }

  /// Credits left in the current period. A period change returns a fresh allotment.
  int get balance {
    final server = _server;
    if (server != null) return (server['balance'] as num?)?.toInt() ?? 0;
    if (_prefs.getString(_periodKey) != _periodId) {
      return OwnerBuild.enabled ? OwnerBuild.testPoints : plan.creditsPerPeriod;
    }
    return _prefs.getInt(_balanceKey) ??
        (OwnerBuild.enabled ? OwnerBuild.testPoints : plan.creditsPerPeriod);
  }

  /// Owner test builds show an open meter and do not run out.
  bool get unlimited => OwnerBuild.enabled && !serverManaged;

  /// Internal monthly capacity for the active plan. The UI shows a percent, not this number.
  int get capacity => plan.creditsPerPeriod;

  /// Remaining share of this period, 0–100. Owner builds stay at 100.
  int get remainingPercent {
    if (unlimited) return 100;
    final cap = capacity;
    if (cap <= 0) return 0;
    return ((balance / cap) * 100).round().clamp(0, 100);
  }

  bool canAfford(int cost) => unlimited || cost <= 0 || balance >= cost;

  Future<void> _rollIfNeeded() async {
    if (_prefs.getString(_periodKey) == _periodId) return;
    await _prefs.setString(_periodKey, _periodId);
    await _prefs.setInt(
      _balanceKey,
      OwnerBuild.enabled ? OwnerBuild.testPoints : plan.creditsPerPeriod,
    );
  }

  /// Owner test builds start on Premium with a large local balance.
  /// Public builds never call this with [OwnerBuild.enabled] set.
  Future<void> applyOwnerGrant() async {
    if (!OwnerBuild.enabled) return;
    await _prefs.setString(_planKey, OwnerBuild.plan.id);
    if (_prefs.getString(_periodKey) != _periodId) {
      await _prefs.setString(_periodKey, _periodId);
      await _prefs.setInt(_balanceKey, OwnerBuild.testPoints);
    } else if ((_prefs.getInt(_balanceKey) ?? 0) <= 0) {
      await _prefs.setInt(_balanceKey, OwnerBuild.testPoints);
    }
    notifyListeners();
  }

  /// Deduct [cost] after a successful paid action. No-ops when [cost] is 0.
  /// Returns `false` if the balance is not enough (nothing is deducted).
  Future<bool> consume(int cost) async {
    if (cost <= 0) return true;
    if (unlimited) return true;
    if (serverManaged) return true; // the proxy already charged
    await _rollIfNeeded();
    final next = balance - cost;
    if (next < 0) return false;
    await _prefs.setInt(_balanceKey, next);
    notifyListeners();
    return true;
  }

  /// Add a top-up pack to the current period. Not called from the UI yet.
  Future<void> addCredits(int amount) async {
    if (amount <= 0) return;
    await _rollIfNeeded();
    await _prefs.setInt(_balanceKey, balance + amount);
    notifyListeners();
  }

  /// Account deletion: forget plan, balance and the server mirror.
  Future<void> resetAll() async {
    for (final k in [_balanceKey, _periodKey, _planKey, _serverKey]) {
      await _prefs.remove(k);
    }
    notifyListeners();
  }

  /// Persist a new tier and start a fresh period with that plan's allotment.
  /// Not called from the UI yet (subscribe is "soon").
  Future<void> setPlan(PlanTier plan) async {
    await _prefs.setString(_planKey, plan.id);
    await _prefs.setString(_periodKey, _periodId);
    await _prefs.setInt(_balanceKey, plan.creditsPerPeriod);
    notifyListeners();
  }
}
