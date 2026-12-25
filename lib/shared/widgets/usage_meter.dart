import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/services/credit_service.dart';
import 'package:material_ui/material_ui.dart';

/// Remaining-usage meter. Shows a percent and a bar, never a point count.
class UsageMeter extends StatelessWidget {
  const UsageMeter({super.key, required this.credits, this.onTap, this.light = false});

  final CreditService credits;
  final VoidCallback? onTap;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final english = Copy.of(context).english;
    final label = usageMeterLabel(
      percent: credits.remainingPercent,
      unlimited: credits.unlimited,
      english: english,
    );
    final fraction = credits.unlimited ? 1.0 : credits.remainingPercent / 100;
    final track = light ? AppColors.white.withValues(alpha: 0.25) : AppColors.navy.withValues(alpha: 0.12);
    final fill = light ? AppColors.gold : AppColors.navy;
    final textColor = light ? AppColors.white : AppColors.navy;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: light ? AppColors.gold : textColor,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 8,
              width: double.infinity,
              child: Stack(
                children: [
                  ColoredBox(color: track, child: const SizedBox.expand()),
                  FractionallySizedBox(
                    widthFactor: fraction.clamp(0.0, 1.0),
                    child: ColoredBox(color: fill, child: const SizedBox.expand()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
