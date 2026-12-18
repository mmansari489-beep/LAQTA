import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/owner_build.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/theme/app_colors.dart';

import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/billing_service.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';

void _soon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(AppStrings.subscribeSoon)));
}

class PlansPage extends StatefulWidget {
  const PlansPage({
    super.key,
    this.showBack = false,
    this.initialYearly = false,
  });

  /// Pushed as a route (from the credits pill / limit dialog) → show header + back.
  final bool showBack;

  /// When true, the yearly price column starts selected (screenshots / tests).
  final bool initialYearly;

  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  late bool _yearly;

  @override
  void initState() {
    super.initState();
    _yearly = widget.initialYearly;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Real Play purchase when billing is ready; «قريباً» otherwise.
  Future<void> _buy(String productId) async {
    final services = AppScope.of(context);
    final result = await services.billing.buy(productId);
    if (!mounted) return;
    switch (result) {
      case BuyResult.started:
        break;
      case BuyResult.soon:
        _soon(context);
      case BuyResult.needsLogin:
        _snack(AppStrings.loginToBuy);
        await Navigator.of(context).pushNamed(AppRoutes.signIn);
      case BuyResult.failed:
        _snack(AppStrings.purchaseFailed);
    }
  }

  Widget _storeButton(String label, String productId, {bool current = false}) {
    final billing = AppScope.of(context).billing;
    return ListenableBuilder(
      listenable: billing,
      builder: (context, _) => ChunkyButton(
        label: current ? AppStrings.currentPlan : label,
        variant: ChunkyVariant.navy,
        busy: billing.busyProduct == productId,
        onPressed: current ? null : () => _buy(productId),
      ),
    );
  }

  String _price(PlanTier tier) =>
      (_yearly ? tier.yearlyPriceSar : tier.monthlyPriceSar).toString();

  String _unit(PlanTier tier) {
    if (tier == PlanTier.free) return AppStrings.sar;
    return _yearly ? AppStrings.perYear : AppStrings.perMonth;
  }

  Widget _subscribeButton(PlanTier tier) => _storeButton(
    AppStrings.subscribeNow,
    BillingProducts.forTier(tier, yearly: _yearly),
    current: AppScope.of(context).credits.plan == tier,
  );

  @override
  Widget build(BuildContext context) {
    final showBack = widget.showBack;
    final body = ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          color: AppColors.navy,
          padding: EdgeInsets.fromLTRB(20, showBack ? 4 : 0, 20, 22),
          child: SafeArea(
            bottom: false,
            top: !showBack,
            child: Column(
              children: [
                if (!showBack) ...[
                  const SizedBox(height: 14),
                  const Text(
                    AppStrings.plansTitle,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 26,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  Copy.of(context).plansHeadline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 24,
                    height: 1.3,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  Copy.of(context).plansSub,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _BillingToggle(
                yearly: _yearly,
                onChanged: (v) => setState(() => _yearly = v),
              ),
              const SizedBox(height: 16),
              _PlanCard(
                badge: AppStrings.free,
                price: _price(PlanTier.free),
                unit: _unit(PlanTier.free),
                features: Copy.of(context).freeFeatures,
                equivalence: planEquivalence(PlanTier.free),
                footerChip: OwnerBuild.enabled ? null : AppStrings.currentPlan,
              ),
              const SizedBox(height: 16),
              _PlanCard(
                badge: AppStrings.pro,
                price: _price(PlanTier.pro),
                unit: _unit(PlanTier.pro),
                features: Copy.of(context).proFeatures,
                equivalence: planEquivalence(PlanTier.pro),
                footer: OwnerBuild.enabled
                    ? const _OwnerPayNote()
                    : _subscribeButton(PlanTier.pro),
              ),
              const SizedBox(height: 16),
              _PlanCard(
                badge: AppStrings.premium,
                tag: AppStrings.recommended,
                price: _price(PlanTier.premium),
                unit: _unit(PlanTier.premium),
                highlighted: true,
                features: Copy.of(context).premiumFeatures,
                equivalence: planEquivalence(PlanTier.premium),
                footerChip: OwnerBuild.enabled ? AppStrings.currentPlan : null,
                footer: OwnerBuild.enabled
                    ? null
                    : _subscribeButton(PlanTier.premium),
              ),
              const SizedBox(height: 16),
              _PlanCard(
                badge: AppStrings.topUpTitle,
                price: '${CreditTopUp.priceSar}',
                unit: AppStrings.sar,
                features: [
                  Copy.of(context).topUpOffer,
                  Copy.of(context).topUpHint,
                ],
                equivalence: topUpEquivalence(),
                footer: OwnerBuild.enabled
                    ? const _OwnerPayNote()
                    : _storeButton(
                        AppStrings.topUpNow,
                        BillingProducts.topUp,
                      ),
              ),
              const SizedBox(height: 16),
              const _CostsCard(),
              const SizedBox(height: 18),
              const Text(
                AppStrings.cancelAnytime,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(height: 4),
              const Text(
                AppStrings.billingNote,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
    if (!showBack) return body;
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: const LaqtaHeader(title: AppStrings.plansTitle),
      body: SafeArea(top: false, child: body),
    );
  }
}

class _OwnerPayNote extends StatelessWidget {
  const _OwnerPayNote();

  @override
  Widget build(BuildContext context) {
    final en = Copy.of(context).english;
    return Text(
      en
          ? 'Google Play checkout is not active in this owner test build.'
          : 'الدفع من Google Play غير مفعّل في نسخة تجربة المالك.',
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w800, height: 1.4),
    );
  }
}

class _BillingToggle extends StatelessWidget {
  const _BillingToggle({required this.yearly, required this.onChanged});

  final bool yearly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OutlineBox(
          color: AppColors.navy,
          radius: 22,
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              _seg(
                label: AppStrings.billingMonthly,
                selected: !yearly,
                onTap: () => onChanged(false),
              ),
              _seg(
                label: AppStrings.billingYearly,
                selected: yearly,
                onTap: () => onChanged(true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        PriceTagChip(label: AppStrings.twoMonthsFree, dark: true, dot: true),
      ],
    );
  }

  Widget _seg({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.gold : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: selected ? AppColors.navy : AppColors.gold,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.badge,
    required this.price,
    required this.unit,
    required this.features,
    this.tag,
    this.equivalence,
    this.footer,
    this.footerChip,
    this.highlighted = false,
  });

  final String badge;
  final String? tag;
  final String? equivalence;
  final String price;
  final String unit;
  final List<String> features;
  final Widget? footer;
  final String? footerChip;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return OutlineBox(
      color: highlighted ? AppColors.gold : AppColors.white,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PriceTagChip(label: badge, dark: highlighted, dot: true),
              if (tag != null) PriceTagChip(label: tag!, dark: true, dot: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                price,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 44,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  unit,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final f in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: highlighted ? AppColors.navy : AppColors.gold,
                      border: Border.all(color: AppColors.navy, width: 3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      f,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (equivalence != null) ...[
            const SizedBox(height: 4),
            Text(
              equivalence!,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppColors.muted,
              ),
            ),
          ],
          if (footerChip != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PriceTagChip(label: footerChip!, dark: true, dot: true),
            ),
          ],
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}

class _CostsCard extends StatelessWidget {
  const _CostsCard();

  @override
  Widget build(BuildContext context) {
    final lines = [
      AppStrings.costPhotoAd,
      AppStrings.costQuickEdit,
      AppStrings.costBackground,
      AppStrings.costVideoManual,
      AppStrings.costVoice,
      AppStrings.costCaptions,
      AppStrings.costVideoAi,
    ];
    return OutlineBox(
      color: AppColors.white,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            AppStrings.costsTitle,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 10),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                line,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
