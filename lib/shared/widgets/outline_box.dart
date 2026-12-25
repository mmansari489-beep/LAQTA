import 'package:laqta/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Signature container: thick gold outline + rounded corners.
class OutlineBox extends StatelessWidget {
  const OutlineBox({
    super.key,
    required this.child,
    this.color = AppColors.white,
    this.radius = 20,
    this.padding = const EdgeInsets.all(14),
    this.width = AppColors.outlineWidth,
    this.onTap,
  });

  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: AppColors.gold, width: width),
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
