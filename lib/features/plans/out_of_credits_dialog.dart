import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:material_ui/material_ui.dart';

/// Friendly dialog when the credit balance can't cover an action.
/// Points the user to Plans (subscribe) and the top-up card.
Future<void> showOutOfCreditsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      child: OutlineBox(
        color: AppColors.gold,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              AppStrings.limitTitle,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
            ),
            const SizedBox(height: 8),
            const Text(
              AppStrings.limitBody,
              style: TextStyle(fontWeight: FontWeight.w600, height: 1.5),
            ),
            const SizedBox(height: 16),
            ChunkyButton(
              label: AppStrings.limitSeePlans,
              variant: ChunkyVariant.navy,
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pushNamed(AppRoutes.plans);
              },
            ),
            const SizedBox(height: 8),
            ChunkyButton(
              label: AppStrings.limitSeeTopUp,
              variant: ChunkyVariant.white,
              height: 48,
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pushNamed(AppRoutes.plans);
              },
            ),
            const SizedBox(height: 8),
            ChunkyButton(
              label: AppStrings.limitLater,
              variant: ChunkyVariant.white,
              height: 48,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
