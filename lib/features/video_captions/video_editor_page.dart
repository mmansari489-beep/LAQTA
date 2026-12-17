import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/viewfinder_frame.dart';
import 'package:material_ui/material_ui.dart';

/// Phase 2 placeholder (UI only): captions under video. No transcription yet.
class VideoEditorPage extends StatefulWidget {
  const VideoEditorPage({super.key});

  @override
  State<VideoEditorPage> createState() => _VideoEditorPageState();
}

class _VideoEditorPageState extends State<VideoEditorPage> {
  String _style = 'box';
  bool _cutSilence = true;
  bool _watermark = true;
  bool _music = false;
  final _caption = TextEditingController(
    text: 'السلام عليكم ورحمة الله وبركاته',
  );

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LaqtaScaffold(
      title: AppStrings.captionsUnder,
      kicker: AppStrings.editorTitle,
      bottom: Container(
        color: AppColors.paper,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChunkyButton(
                label: AppStrings.exportTiktok,
                onPressed: () => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text(AppStrings.exportSoon)),
                  ),
              ),
              const SizedBox(height: 6),
              const Text(
                AppStrings.exportHint,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        children: [
          AspectRatio(
            aspectRatio: 1.15,
            child: ViewfinderFrame(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/demo/controller-hero.jpg',
                    fit: BoxFit.cover,
                  ),
                  const Positioned(
                    top: 14,
                    right: 14,
                    child: PriceBadge('00:04 / 00:12'),
                  ),
                  Center(
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.navy, width: 3),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 30,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 22,
                    child: _CaptionPreview(text: _caption.text, style: _style),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _caption,
            onChanged: (_) => setState(() {}),
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'عدّل الكتابة',
              filled: true,
              fillColor: AppColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.gold, width: 2.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.gold, width: 2.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.gold, width: 3),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle(AppStrings.captionStyle),
          Row(
            children: [
              _StyleCard(
                AppStrings.styleClassic,
                'classic',
                _style,
                (v) => setState(() => _style = v),
              ),
              const SizedBox(width: 8),
              _StyleCard(
                AppStrings.styleBox,
                'box',
                _style,
                (v) => setState(() => _style = v),
              ),
              const SizedBox(width: 8),
              _StyleCard(
                AppStrings.styleLaqta,
                'laqta',
                _style,
                (v) => setState(() => _style = v),
              ),
            ],
          ),
          const SizedBox(height: 18),
          OutlineBox(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SwitchRow(
                  AppStrings.cutSilence,
                  AppStrings.cutSilenceHint,
                  _cutSilence,
                  (v) => setState(() => _cutSilence = v),
                ),
                const Divider(height: 0, thickness: 2.5),
                _SwitchRow(
                  AppStrings.watermark,
                  AppStrings.watermarkHint,
                  _watermark,
                  (v) => setState(() => _watermark = v),
                ),
                const Divider(height: 0, thickness: 2.5),
                _SwitchRow(
                  AppStrings.bgMusic,
                  AppStrings.bgMusicHint,
                  _music,
                  (v) => setState(() => _music = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PriceBadge extends StatelessWidget {
  const PriceBadge(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.gold,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.navy, width: 2.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Colors.red,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ],
    ),
  );
}

class _CaptionPreview extends StatelessWidget {
  const _CaptionPreview({required this.text, required this.style});
  final String text;
  final String style;

  @override
  Widget build(BuildContext context) {
    final fill = switch (style) {
      'laqta' => AppColors.gold,
      'box' => AppColors.navy,
      _ => Colors.transparent,
    };
    final fg = switch (style) {
      'laqta' => AppColors.navy,
      'box' => AppColors.gold,
      _ => AppColors.white,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
        border: style == 'classic'
            ? null
            : Border.all(color: AppColors.gold, width: 2.5),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w900,
          fontSize: 17,
          shadows: style == 'classic'
              ? const [Shadow(blurRadius: 8, color: AppColors.navy)]
              : null,
        ),
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard(this.label, this.id, this.selected, this.onSelect);
  final String label;
  final String id;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: OutlineBox(
        color: selected == id ? AppColors.gold : AppColors.white,
        radius: 16,
        padding: const EdgeInsets.symmetric(vertical: 14),
        onTap: () => onSelect(id),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow(this.title, this.subtitle, this.value, this.onChanged);
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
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
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
