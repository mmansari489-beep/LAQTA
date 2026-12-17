import 'package:laqta/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Small brand mark shown on Free-plan previews.
class LaqtaWatermark extends StatelessWidget {
  const LaqtaWatermark({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.navy.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.gold, width: 1.5),
        ),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            'لقطة · LAQTA',
            style: TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}
