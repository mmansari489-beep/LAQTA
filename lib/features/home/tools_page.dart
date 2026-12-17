import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:material_ui/material_ui.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    void soon() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.comingPhase3)));
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: const SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(top: 14),
              child: Text(
                AppStrings.toolsTitle,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                  color: AppColors.gold,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _Row(
                Icons.smart_display_outlined,
                'فيديو بكتابة',
                'كتابة تحت الفيديو باللهجة السعودية · المرحلة ٢',
                () => Navigator.of(context).pushNamed(AppRoutes.editor),
              ),
              _Row(
                Icons.mic_none_rounded,
                'صوت سعودي',
                AppStrings.comingPhase3,
                soon,
              ),
              _Row(
                Icons.image_outlined,
                'إزالة الخلفية',
                AppStrings.comingPhase3,
                soon,
              ),
              _Row(
                Icons.grid_view_rounded,
                'قوالب جاهزة',
                'عرض اليوم، وصلنا جديد، تخفيضات',
                soon,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlineBox(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold, width: 2.5),
              ),
              child: Icon(icon, color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded),
          ],
        ),
      ),
    );
  }
}
