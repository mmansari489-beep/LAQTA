import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/video_captions/video_editor_page.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final settings = AppScope.of(context).settings;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    Future<void> pickVideo() async {
      try {
        final video = await AppScope.of(context).images.pickVideo(
          ImageSource.gallery,
        );
        if (video == null || !context.mounted) return;
        await Navigator.of(context).pushNamed(
          AppRoutes.editor,
          arguments: VideoEditorArgs(path: video.path, name: video.name),
        );
      } on ApiException catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    }

    void setLang(String code) {
      settings.setAdLanguage(code);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              code == 'en' ? copy.languageSetForeign : copy.languageSetArabic,
            ),
          ),
        );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                copy.toolsTitle,
                style: const TextStyle(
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              SectionTitle(copy.toolsVideoGroup),
              _Tile(
                Icons.smart_display_outlined,
                copy.toolVideoTitle,
                copy.toolVideoSub,
                pickVideo,
                rtl: rtl,
              ),
              const SizedBox(height: 8),
              SectionTitle(copy.toolsSpeechGroup),
              _Tile(
                Icons.record_voice_over_outlined,
                copy.toolArabicTitle,
                copy.toolSpeechSub,
                () => setLang('ar'),
                rtl: rtl,
                selected: settings.adLanguage == 'ar',
              ),
              _Tile(
                Icons.translate_rounded,
                copy.toolForeignTitle,
                copy.toolSpeechSub,
                () => setLang('en'),
                rtl: rtl,
                selected: settings.adLanguage == 'en',
              ),
              const SizedBox(height: 8),
              SectionTitle(copy.toolsSoonGroup),
              _Tile(
                Icons.auto_awesome_outlined,
                copy.toolSoonTitle,
                copy.toolSoonSub,
                () {},
                rtl: rtl,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(
    this.icon,
    this.title,
    this.subtitle,
    this.onTap, {
    required this.rtl,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool rtl;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlineBox(
        onTap: onTap,
        color: selected ? AppColors.gold : AppColors.white,
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: selected ? AppColors.navy : AppColors.gold,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: selected ? AppColors.gold : AppColors.navy,
              ),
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
            Icon(rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
