import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:material_ui/material_ui.dart';

/// Selectable outlined chip (platform/tone pickers, quick-edit chips).
class ChoiceTag extends StatelessWidget {
  const ChoiceTag({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.selectedColor = AppColors.gold,
    this.selectedTextColor = AppColors.navy,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final Color selectedColor;
  final Color selectedTextColor;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? selectedColor : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.gold, width: 2.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy || onTap == null
            ? null
            : () {
                Haptics.tap();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: selected ? selectedTextColor : AppColors.navy,
            ),
          ),
        ),
      ),
    );
  }
}

/// Price-tag styled chip (hashtags, "best time", price).
/// [dark] = black pill with yellow text (the price).
class PriceTagChip extends StatelessWidget {
  const PriceTagChip({
    super.key,
    required this.label,
    this.dark = false,
    this.dot = false,
  });

  final String label;
  final bool dark;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.gold : AppColors.navy;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? AppColors.navy : AppColors.gold,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold, width: 2.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dark ? AppColors.gold : AppColors.navy,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
