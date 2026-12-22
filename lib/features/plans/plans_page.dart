import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/owner_build.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/theme/app_colors.dart';

import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';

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

  String _price(PlanTier tier) =>
      (_yearly ? tier.yearlyPriceSar : tier.monthlyPriceSar).toString();

  String _unit(PlanTier tier) {
    if (tier == PlanTier.free) return AppStrings.sar;
    return _yearly ? AppStrings.perYear : AppStrings.perMonth;
  }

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
                equivalence: Copy.of(context).pick('استخدام شهري عادي', 'Standard monthly usage'),
                footerChip: OwnerBuild.enabled ? null : AppStrings.currentPlan,
              ),
              const SizedBox(height: 16),
              _PlanCard(
                badge: AppStrings.pro,
                price: _price(PlanTier.pro),
                unit: _unit(PlanTier.pro),
                features: Copy.of(context).proFeatures,
                equivalence: Copy.of(context).pick('استخدام شهري أكبر', 'Larger monthly usage'),
                footer: const _OwnerPayNote(),
              ),
              const SizedBox(height: 16),
              _PlanCard(
                badge: AppStrings.premium,
                tag: AppStrings.recommended,
                price: _price(PlanTier.premium),
                unit: _unit(PlanTier.premium),
                highlighted: true,
                features: Copy.of(context).premiumFeatures,
                equivalence: Copy.of(context).pick('أعلى استخدام شهري', 'Highest monthly usage'),
                footerChip: OwnerBuild.enabled ? AppStrings.currentPlan : null,
                footer: const _OwnerPayNote(),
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
                equivalence: Copy.of(context).pick('يزيد الاستخدام المتاح', 'Adds available usage'),
                footer: const _OwnerPayNote(),
              ),
              const SizedBox(height: 16),
              const _CompareTable(),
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
      key: const ValueKey('play-unavailable'),
      en
          ? 'Google Play checkout is not available yet.'
          : 'الدفع من Google Play غير متاح حالياً.',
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

class _CompareTable extends StatelessWidget {
  const _CompareTable();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final rows = <(String, bool, bool, bool)>[
      (copy.pick('إعلان من صورة', 'Photo ad'), true, true, true),
      (copy.pick('تعديل فيديو يدوي', 'Manual video edit'), true, true, true),
      (copy.pick('علامة LAQTA', 'LAQTA watermark'), true, false, false),
      (copy.pick('تعديل فيديو بالذكاء', 'AI video edit'), false, true, true),
      (copy.pick('خلفيات استوديو', 'Studio backgrounds'), false, true, true),
      (copy.pick('بيانات المتجر تلقائيًا', 'Store profile on the ad'), false, true, true),
      (copy.pick('قوالب حسب المجال', 'Niche templates'), false, false, true),
      (copy.pick('استخدام أكبر', 'Larger usage'), false, true, true),
      (copy.pick('أقوى ذكاء', 'Strongest AI'), false, false, true),
      (copy.pick('أولوية السرعة', 'Priority speed'), false, false, true),
    ];
    Widget mark(bool on) => Text(
      on ? '✓' : '✗',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontWeight: FontWeight.w900,
        fontSize: 16,
        color: on ? AppColors.navy : AppColors.muted,
      ),
    );
    return OutlineBox(
      color: AppColors.white,
      radius: 24,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.pick('مقارنة الباقات', 'Compare plans'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Expanded(flex: 3, child: SizedBox()),
              Expanded(child: Text(AppStrings.free, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12))),
              Expanded(child: Text(AppStrings.pro, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12))),
              Expanded(child: Text(AppStrings.premium, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12))),
            ],
          ),
          const SizedBox(height: 6),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      row.$1,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                  Expanded(child: mark(row.$2)),
                  Expanded(child: mark(row.$3)),
                  Expanded(child: mark(row.$4)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
