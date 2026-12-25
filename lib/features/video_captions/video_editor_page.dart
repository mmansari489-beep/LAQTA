import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/plans/out_of_credits_dialog.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/features/video_captions/clip_source.dart';
import 'package:laqta/features/video_captions/video_edit_plan.dart';
import 'package:laqta/features/video_captions/video_media.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/laqta_watermark.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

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
  double _volume = 1;
  String _position = 'bottom';
  String _filter = 'none';
  String _aspect = '9:16';
  int _rotation = 0;
  String _tool = 'trim';
  Color _color = AppColors.gold;
  String? _hook;
  final _overlay = TextEditingController();
  VideoPlayerController? _player;
  bool _playerReady = false;

  String? get _clip {
    final path = widget.args.path;
    if (path != null && path.isNotEmpty) return path;
    final query = Uri.base.queryParameters['clip'];
    if (query != null && query.isNotEmpty) return query;
    return null;
  }

  double get _duration {
    final value = _player?.value.duration.inMilliseconds ?? 0;
    return value > 0 ? value / 1000 : 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    _language = AppScope.of(context).settings.adDialect;
    final clip = _clip;
    if (clip != null) _openClip(clip);
  }

  Future<void> _openClip(String path) async {
    final player = controllerForClip(path);
    _player = player;
    try {
      await player.initialize();
      await player.setLooping(true);
      player.addListener(() {
        if (mounted) setState(() {});
      });
      if (mounted) setState(() => _playerReady = true);
    } on Object {
      if (mounted) setState(() => _playerReady = false);
    }
  }

  @override
  void dispose() {
    _overlay.dispose();
    _player?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    final player = _player;
    if (player == null || !_playerReady) return;
    if (player.value.isPlaying) {
      player.pause();
    } else {
      final start = _start * _duration;
      if (player.value.position.inMilliseconds / 1000 < start) {
        player.seekTo(Duration(milliseconds: (start * 1000).round()));
      }
      player.play();
      player.setPlaybackSpeed(_speed);
      player.setVolume(_muted ? 0 : _volume);
    }
  }

  void _applyPlan(VideoEditPlan plan) {
    if (plan.hook.isNotEmpty) _hook = plan.hook;
    _speed = plan.speed;
    _filter = plan.filter;
    _aspect = plan.aspect;
    _rotation = plan.rotation;
    final duration = _duration;
    if (plan.trimEnd > plan.trimStart) {
      _start = (plan.trimStart / duration).clamp(0, 0.8);
      _end = (plan.trimEnd / duration).clamp(0.2, 1);
    }
    final caption = plan.captions.isEmpty ? plan.hook : plan.captions.first.text;
    if (caption.isNotEmpty && _overlay.text.trim().isEmpty) {
      _overlay.text = caption;
      _position = plan.captions.isEmpty ? 'top' : plan.captions.first.position;
    }
    _player?.setPlaybackSpeed(_speed);
  }

  Future<void> _run(String mode, int cost) async {
    final services = AppScope.of(context);
    final copy = Copy.of(context);
    final clip = _clip;
    if (clip == null) {
      _snack(copy.videoNoFile);
      return;
    }
    if (!services.credits.canAfford(cost)) {
      await showOutOfCreditsDialog(context);
      return;
    }
    setState(() => _busy = true);
    try {
      if (mode == 'ai') {
        final frames = await extractClipFrames(clip);
        final result = await services.ads.videoEdit(
          mode: mode,
          language: _language,
          currency: services.settings.adCurrency,
          tone: services.settings.defaultTone,
          platform: 'tiktok',
          plan: services.credits.plan,
          hint: _overlay.text.trim(),
          duration: _duration,
          frames: frames,
        );
        _applyPlan(result.plan);
        _ad = result.ad;
        if (_overlay.text.trim().isEmpty) _overlay.text = result.ad.description;
      }
      final exported = await exportEditedClip(
        VideoExportRequest(
          src: clip,
          start: _start * _duration,
          end: _end * _duration,
          speed: _speed,
          muted: _muted,
          volume: _volume,
          filter: _filter,
          aspect: _aspect,
          rotation: _rotation,
          text: _overlay.text.trim(),
          textPosition: _position,
          hook: _hook ?? '',
          watermark: services.credits.plan == PlanTier.free,
        ),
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
      final ad = _ad ??
          GeneratedAd(
            title: _hook ?? copy.videoManualTitle,
            description: _overlay.text.trim().isEmpty
                ? (_hook ?? copy.videoManualTitle)
                : _overlay.text.trim(),
            hashtags: const [],
          );
      await services.history.add(
        platform: 'tiktok',
        tone: services.settings.defaultTone,
        ad: ad,
        kind: 'video',
      );
      await deliverClip(exported);
      if (!mounted) return;
      setState(() {
        _ad = ad;
        _saved = true;
      });
      return;
    } on ApiException catch (e) {
      if (e.statusCode == 402 && mounted) {
        await showOutOfCreditsDialog(context);
        return;
      }
      if (mounted) _snack(copy.videoAiFailed);
      return;
    } on Object {
      if (mounted) {
        _snack(mode == 'ai' ? copy.videoAiFailed : copy.videoExportFailed);
      }
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
                onTap: () {
                  final plan = AppScope.of(context).credits.plan;
                  if (!plan.allowsAiVideo) {
                    _snack(copy.aiVideoLock);
                    return;
                  }
                  setState(() => _mode = _Mode.ai);
                },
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
              if (_mode == _Mode.manual) ...[
                const SizedBox(height: 8),
                _Toolbar(
                  selected: _tool,
                  onSelect: (tool) => setState(() => _tool = tool),
                ),
              ],
              const SizedBox(height: 12),
              _Preview(
                caption: _ad?.description ?? _overlay.text,
                color: _color,
                position: _position,
                hasFile: _clip != null,
                hook: _hook,
                showWatermark:
                    AppScope.of(context).credits.plan == PlanTier.free,
                player: _player,
                ready: _playerReady,
                aspect: _aspect,
                filter: _filter,
                rotation: _rotation,
                onPlay: _togglePlay,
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
                    selected: _language.startsWith('ar'),
                    onTap: () => setState(() => _language = 'ar-SA'),
                  ),
                  ChoiceTag(
                    label: copy.foreignSpeech,
                    selected: _language.startsWith('en'),
                    onTap: () => setState(() => _language = 'en-US'),
                  ),
                ],
              ),
              if (_mode == _Mode.manual) ...[
                const SizedBox(height: 12),
                if (_tool == 'trim') ...[
                SectionTitle(copy.videoTrim),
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
                ] else if (_tool == 'speed') ...[
                Text(copy.videoSpeed),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final speed in [0.5, 1.0, 1.5, 2.0])
                      ChoiceTag(
                        label: '${speed}x',
                        selected: _speed == speed,
                        onTap: () {
                          setState(() => _speed = speed);
                          _player?.setPlaybackSpeed(speed);
                        },
                      ),
                  ],
                ),
                ] else if (_tool == 'audio') ...[
                OutlineBox(
                  child: Row(
                    children: [
                      Expanded(child: Text(copy.videoMute)),
                      Switch(
                        value: _muted,
                        onChanged: (v) {
                          setState(() => _muted = v);
                          _player?.setVolume(v ? 0 : _volume);
                        },
                      ),
                    ],
                  ),
                ),
                Text(copy.videoVolume),
                Slider(
                  value: _volume,
                  activeColor: AppColors.gold,
                  onChanged: (v) {
                    setState(() => _volume = v);
                    if (!_muted) _player?.setVolume(v);
                  },
                ),
                ] else if (_tool == 'filter') ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final filter in ['none', 'warm', 'cool', 'mono', 'bright'])
                      ChoiceTag(
                        label: filter,
                        selected: _filter == filter,
                        onTap: () => setState(() => _filter = filter),
                      ),
                  ],
                ),
                ] else if (_tool == 'aspect') ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final aspect in ['9:16', '1:1', '16:9'])
                      ChoiceTag(
                        key: ValueKey('aspect-$aspect'),
                        label: aspect,
                        selected: _aspect == aspect,
                        onTap: () => setState(() => _aspect = aspect),
                      ),
                  ],
                ),
                ] else if (_tool == 'rotate') ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final turn in [0, 90, 180, 270])
                      ChoiceTag(
                        label: '$turn°',
                        selected: _rotation == turn,
                        onTap: () => setState(() => _rotation = turn),
                      ),
                  ],
                ),
                ] else ...[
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
          if (cost.isNotEmpty) PriceTagChip(label: cost, dark: true),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final tools = <(String, IconData, String)>[
      ('trim', Icons.content_cut, copy.videoTrim),
      ('text', Icons.title, copy.videoText),
      ('speed', Icons.speed, copy.videoSpeed),
      ('audio', Icons.volume_up_rounded, copy.videoMute),
      ('filter', Icons.filter, copy.pick('فلاتر', 'Filters')),
      ('aspect', Icons.aspect_ratio, copy.pick('مقاس', 'Size')),
      ('rotate', Icons.rotate_right, copy.pick('تدوير', 'Rotate')),
    ];
    return SizedBox(
      key: const ValueKey('video-toolbar'),
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tools.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (id, icon, label) = tools[index];
          final on = id == selected;
          return InkWell(
            key: ValueKey('tool-$id'),
            onTap: () => onSelect(id),
            child: Container(
              width: 68,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: on ? AppColors.gold : AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.gold, width: 2),
              ),
              child: Column(
                children: [
                  Icon(icon, color: AppColors.navy, size: 22),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          );
        },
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
    required this.player,
    required this.ready,
    required this.aspect,
    required this.filter,
    required this.rotation,
    required this.onPlay,
  });

  final String caption;
  final Color color;
  final String position;
  final bool hasFile;
  final String? hook;
  final bool showWatermark;
  final VideoPlayerController? player;
  final bool ready;
  final String aspect;
  final String filter;
  final int rotation;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final align = switch (position) {
      'top' => Alignment.topCenter,
      'middle' => Alignment.center,
      _ => Alignment.bottomCenter,
    };
    final ratio = switch (aspect) {
      '1:1' => 1.0,
      '16:9' => 16 / 9,
      _ => 9 / 14,
    };
    return AspectRatio(
      aspectRatio: ratio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.gold, width: 3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
          children: [
            if (ready && player != null)
              Positioned.fill(
                child: ColorFiltered(
                  colorFilter: _filterFor(filter),
                  child: Transform.rotate(
                    angle: rotation * 3.1415926535 / 180,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: player!.value.size.width,
                        height: player!.value.size.height,
                        child: VideoPlayer(player!),
                      ),
                    ),
                  ),
                ),
              )
            else
              Center(
                child: Icon(
                  hasFile ? Icons.play_circle_outline : Icons.movie_outlined,
                  color: AppColors.gold,
                  size: 56,
                ),
              ),
            if (ready)
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onPlay,
                    child: Center(
                      child: Icon(
                        player!.value.isPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_fill,
                        color: AppColors.gold.withValues(alpha: 0.9),
                        size: 56,
                      ),
                    ),
                  ),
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
      ),
    );
  }
}

ColorFilter _filterFor(String name) {
  const identity = ColorFilter.matrix(<double>[
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ]);
  return switch (name) {
    'warm' => const ColorFilter.matrix(<double>[
      1.15, 0, 0, 0, 8,
      0, 1.02, 0, 0, 0,
      0, 0, 0.85, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    'cool' => const ColorFilter.matrix(<double>[
      0.9, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1.15, 0, 8,
      0, 0, 0, 1, 0,
    ]),
    'mono' => const ColorFilter.matrix(<double>[
      0.33, 0.33, 0.33, 0, 0,
      0.33, 0.33, 0.33, 0, 0,
      0.33, 0.33, 0.33, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    'bright' => const ColorFilter.matrix(<double>[
      1.15, 0, 0, 0, 12,
      0, 1.15, 0, 0, 12,
      0, 0, 1.15, 0, 12,
      0, 0, 0, 1, 0,
    ]),
    _ => identity,
  };
}
