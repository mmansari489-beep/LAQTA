import 'package:laqta/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Camera viewfinder corner brackets (the logo motif) around [child].
/// With [border] it also draws the thick rounded outline (photo frames).
class ViewfinderFrame extends StatelessWidget {
  const ViewfinderFrame({
    super.key,
    required this.child,
    this.border = true,
    this.radius = 22,
    this.color = AppColors.gold,
    this.cornerInset = 10,
    this.armLength = 22,
  });

  final Widget child;
  final bool border;
  final double radius;
  final Color color;
  final double cornerInset;
  final double armLength;

  @override
  Widget build(BuildContext context) {
    final inner = border
        ? Container(
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: color, width: AppColors.outlineWidth),
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          )
        : child;
    return CustomPaint(
      foregroundPainter: _Corners(
        color: color,
        inset: cornerInset,
        arm: armLength,
        radius: border ? radius - 6 : 14,
      ),
      child: inner,
    );
  }
}

class _Corners extends CustomPainter {
  _Corners({
    required this.color,
    required this.inset,
    required this.arm,
    required this.radius,
  });

  final Color color;
  final double inset;
  final double arm;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final l = inset, t = inset, r = size.width - inset, b = size.height - inset;
    final rad = radius.clamp(0, arm);
    Path corner(double x, double y, double dx, double dy) => Path()
      ..moveTo(x + dx * arm, y)
      ..lineTo(x + dx * rad, y)
      ..quadraticBezierTo(x, y, x, y + dy * rad)
      ..lineTo(x, y + dy * arm);
    canvas
      ..drawPath(corner(l, t, 1, 1), p)
      ..drawPath(corner(r, t, -1, 1), p)
      ..drawPath(corner(l, b, 1, -1), p)
      ..drawPath(corner(r, b, -1, -1), p);
  }

  @override
  bool shouldRepaint(_Corners old) =>
      old.color != color ||
      old.inset != inset ||
      old.arm != arm ||
      old.radius != radius;
}
