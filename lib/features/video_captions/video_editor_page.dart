import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/plans/out_of_credits_dialog.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/laqta_watermark.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';

class VideoEditorArgs {
  const VideoEditorArgs({this.path, this.name});

  final String? path;
  final String? name;
}

/// Two ways to edit a video: AI (10 pts) or manual (5 pts, charged on save).
class VideoEditorPage extends StatefulWidget {
  const VideoEditorPage({super.key, this.args = const VideoEditorArgs()});

  final VideoEditorArgs args;

  @override
  State<VideoEditorPage> createState() => _VideoEditorPageState();
}

enum _Mode { choose, ai, manual }

class _VideoEditorPageState extends State<VideoEditorPage> {
  _Mode _mode = _Mode.choose;
  String _language = 'ar';
  bool _seeded = false;
  bool _busy = false;
  bool _saved = false;
  GeneratedAd? _ad;

  double _start = 0;
  double _end = 1;
  double _speed = 1;
  bool _muted = false;
  String _position = 'bottom';
  Color _color = AppColors.gold;
  String? _hook;
  final _overlay = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    _language = AppScope.of(context).settings.adLanguage;
  }

  @override
  void dispose() {
    _overlay.dispose();
    super.dispose();
  }

  Future<void> _run(String mode, int cost) async {
    final services = AppScope.of(context);
    if (!services.credits.canAfford(cost)) {
      await showOutOfCreditsDialog(context);
      return;
    }
    setState(() => _busy = true);
    try {
      final ad = await services.ads.videoEdit(
        mode: mode,
        language: _language,
        tone: services.settings.defaultTone,
        platform: 'tiktok',
        plan: services.credits.plan,
        hint: _overlay.text.trim(),
      );
      final charged = await services.credits.consume(cost);
      if (!charged) {
        if (mounted) await showOutOfCreditsDialog(context);
        return;
      }
      await services.settings.recordUse(
        mode == 'ai' ? 'videoAi' : 'videoManual',
        cost,
      );
      final hook = _hook;
      final saved = (hook == null || hook.isEmpty || ad.description.startsWith(hook))
          ? ad
          : GeneratedAd(
              title: ad.title,
              description: '$hook\n${ad.description}',
              hashtags: ad.hashtags,
              suggestedPrice: ad.suggestedPrice,
              bestTime: ad.bestTime,
              source: ad.source,
            );
      await services.history.add(
        platform: 'tiktok',
        tone: services.settings.defaultTone,
        ad: saved,
        kind: 'video',
      );
      if (!mounted) return;
      setState(() {
        _ad = saved;
        _saved = true;
        if (_overlay.text.trim().isEmpty) _overlay.text = ad.description;
      });
    } on ApiException catch (e) {
      if (e.statusCode == 402 && mounted) {
        await showOutOfCreditsDialog(context);
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final title = switch (_mode) {
      _Mode.choose => copy.videoChooseTitle,
      _Mode.ai => copy.videoAiTitle,
      _Mode.manual => copy.videoManualTitle,
    };
    return PopScope(
      canPop: _mode == _Mode.choose,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mode != _Mode.choose) {
          setState(() => _mode = _Mode.choose);
        }
      },
      child: LaqtaScaffold(
        title: title,
        kicker: _mode == _Mode.choose ? copy.videoChooseKicker : null,
        bottom: _mode == _Mode.choose
            ? null
            : Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ChunkyButton(
                        label: _saved
                            ? copy.videoSaved
                            : (_mode == _Mode.ai
                                  ? copy.videoGenerate
                                  : copy.videoSave),
                        busy: _busy,
                        onPressed: _saved
                            ? null
                            : () => _run(
                                _mode == _Mode.ai ? 'ai' : 'manual',
                                _mode == _Mode.ai
                                    ? CreditCosts.videoAi
                                    : CreditCosts.videoManual,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            if (_mode == _Mode.choose) ...[
              if ((widget.args.name ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    widget.args.name!,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              if (widget.args.path == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(copy.videoNoFile),
                ),
              _Choice(
                key: const ValueKey('ai-edit'),
                icon: Icons.auto_awesome,
                title: copy.videoAiTitle,
                subtitle: copy.videoAiSub,
                cost: copy.videoAiCost,
                onTap: () => setState(() => _mode = _Mode.ai),
              ),
              const SizedBox(height: 12),
              _Choice(
                icon: Icons.tune_rounded,
                title: copy.videoManualTitle,
                subtitle: copy.videoManualSub,
                cost: copy.videoManualCost,
                onTap: () => setState(() => _mode = _Mode.manual),
              ),
            ] else ...[
              Text(
                copy.hookLabel,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hook in copy.hooks)
                    ChoiceTag(
                      label: hook,
                      selected: _hook == hook,
                      onTap: () => setState(() {
                        _hook = hook;
                        if (_overlay.text.trim().isEmpty) {
                          _overlay.text = hook;
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _Preview(
                caption: _ad?.description ?? _overlay.text,
                color: _color,
                position: _position,
                hasFile: widget.args.path != null,
                hook: _hook,
                showWatermark:
                    AppScope.of(context).credits.plan == PlanTier.free,
              ),
              if (AppScope.of(context).credits.plan == PlanTier.free) ...[
                const SizedBox(height: 6),
                Text(
                  copy.watermarkNote,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              SectionTitle(copy.adLanguage),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceTag(
                    label: copy.arabicSpeech,
                    selected: _language == 'ar',
                    onTap: () => setState(() => _language = 'ar'),
                  ),
                  ChoiceTag(
                    label: copy.foreignSpeech,
                    selected: _language == 'en',
                    onTap: () => setState(() => _language = 'en'),
                  ),
                ],
              ),
              if (_mode == _Mode.manual) ...[
                const SizedBox(height: 16),
                SectionTitle(copy.videoPlayback),
                Text(copy.videoStart),
                Slider(
                  value: _start,
                  max: 0.8,
                  activeColor: AppColors.gold,
                  onChanged: (v) => setState(() {
                    _start = v;
                    if (_end <= _start) _end = (_start + 0.1).clamp(0.1, 1);
                  }),
                ),
                Text(copy.videoEnd),
                Slider(
                  value: _end,
                  min: 0.2,
                  max: 1,
                  activeColor: AppColors.gold,
                  onChanged: (v) => setState(() {
                    _end = v;
                    if (_end <= _start) _start = (_end - 0.1).clamp(0, 0.8);
                  }),
                ),
                const SizedBox(height: 8),
                Text(copy.videoSpeed),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final speed in [0.5, 1.0, 1.5, 2.0])
                      ChoiceTag(
                        label: '${speed}x',
                        selected: _speed == speed,
                        onTap: () => setState(() => _speed = speed),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlineBox(
                  child: Row(
                    children: [
                      Expanded(child: Text(copy.videoMute)),
                      Switch(
                        value: _muted,
                        onChanged: (v) => setState(() => _muted = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionTitle(copy.videoText),
                TextField(
                  controller: _overlay,
                  maxLines: 3,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.gold,
                        width: 2.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(copy.videoPosition),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceTag(
                      label: copy.videoTop,
                      selected: _position == 'top',
                      onTap: () => setState(() => _position = 'top'),
                    ),
                    ChoiceTag(
                      label: copy.videoMiddle,
                      selected: _position == 'middle',
                      onTap: () => setState(() => _position = 'middle'),
                    ),
                    ChoiceTag(
                      label: copy.videoBottom,
                      selected: _position == 'bottom',
                      onTap: () => setState(() => _position = 'bottom'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(copy.videoColor),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final color in [AppColors.gold, AppColors.white, AppColors.navy])
                      GestureDetector(
                        onTap: () => setState(() => _color = color),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == color
                                  ? AppColors.navy
                                  : AppColors.gold,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (_ad != null) ...[
                const SizedBox(height: 16),
                OutlineBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _ad!.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(_ad!.description, style: const TextStyle(height: 1.5)),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.cost,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String cost;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlineBox(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.gold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PriceTagChip(label: cost, dark: true),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.caption,
    required this.color,
    required this.position,
    required this.hasFile,
    required this.hook,
    required this.showWatermark,
  });

  final String caption;
  final Color color;
  final String position;
  final bool hasFile;
  final String? hook;
  final bool showWatermark;

  @override
  Widget build(BuildContext context) {
    final align = switch (position) {
      'top' => Alignment.topCenter,
      'middle' => Alignment.center,
      _ => Alignment.bottomCenter,
    };
    return AspectRatio(
      aspectRatio: 9 / 14,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.gold, width: 3),
        ),
        child: Stack(
          children: [
            Center(
              child: Icon(
                hasFile ? Icons.play_circle_outline : Icons.movie_outlined,
                color: AppColors.gold,
                size: 56,
              ),
            ),
            if (hook != null && hook!.isNotEmpty)
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Text(
                    hook!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            if (showWatermark)
              const PositionedDirectional(
                top: 12,
                end: 12,
                child: LaqtaWatermark(),
              ),
            if (caption.trim().isNotEmpty)
              Align(
                alignment: align,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    caption.trim(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
