import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:material_ui/material_ui.dart';

enum ChunkyVariant { gold, navy, white }

/// Big rounded button with the thick black outline.
class ChunkyButton extends StatelessWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ChunkyVariant.gold,
    this.icon,
    this.busy = false,
    this.height = 56,
    this.expanded = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final ChunkyVariant variant;
  final IconData? icon;
  final bool busy;
  final double height;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (variant) {
      ChunkyVariant.gold => (AppColors.gold, AppColors.navy),
      ChunkyVariant.navy => (AppColors.navy, AppColors.gold),
      ChunkyVariant.white => (AppColors.white, AppColors.navy),
    };
    final disabled = onPressed == null && !busy;
    final child = busy
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 3, color: fg),
          )
        : Padding(
            padding: EdgeInsets.symmetric(horizontal: expanded ? 0 : 22),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
              ],
            ),
          );
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: ConstrainedBox(
        // Grows with big system fonts instead of overflowing.
        constraints: BoxConstraints(
          minHeight: height,
          minWidth: expanded ? double.infinity : 0,
        ),
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(
              color: AppColors.gold,
              width: AppColors.outlineWidth,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy || onPressed == null
                ? null
                : () {
                    Haptics.tap();
                    onPressed!();
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
