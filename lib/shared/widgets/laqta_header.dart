import 'package:laqta/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The logo in a thick-outlined rounded box (app bar identity).
class LogoBadge extends StatelessWidget {
  const LogoBadge({super.key, this.size = 44, this.onLongPress});

  final double size;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: AppColors.gold, width: 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset('assets/brand/logo-icon.png', fit: BoxFit.cover),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.navy,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.gold, width: 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: AppColors.gold),
          ),
        ),
      ),
    );
  }
}

/// Navy top bar: back box (start), centered title, logo (end).
class LaqtaHeader extends StatelessWidget implements PreferredSizeWidget {
  const LaqtaHeader({
    super.key,
    required this.title,
    this.kicker,
    this.showBack = true,
  });

  final String title;
  final String? kicker;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.navy,
      child: SafeArea(
        bottom: false,
        // Fixed-height bar: let big system fonts grow, but only a little.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: SizedBox(
            height: 72,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: showBack
                        ? _IconBox(
                            icon: Icons.chevron_right_rounded,
                            tooltip: 'رجوع',
                            onTap: () => Navigator.of(context).maybePop(),
                          )
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (kicker != null)
                          Text(
                            kicker!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                              color: AppColors.mutedOnNavy,
                            ),
                          ),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1.2,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 44, child: LogoBadge()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Scaffold with the yellow header and cream body.
class LaqtaScaffold extends StatelessWidget {
  const LaqtaScaffold({
    super.key,
    required this.title,
    this.kicker,
    required this.body,
    this.bottom,
  });

  final String title;
  final String? kicker;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: LaqtaHeader(title: title, kicker: kicker),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: bottom,
    );
  }
}
