import 'dart:async';

import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/shell/app_shell.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/home/recent_post_card.dart';
import 'package:laqta/features/video_captions/video_editor_page.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/history_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/usage_meter.dart';
import 'package:laqta/features/snap_post/example_ad.dart';
import 'package:laqta/shared/widgets/viewfinder_frame.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SoftEntrance(
          index: 0,
          child: Container(
            color: AppColors.navy,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  _HomeTopBar(services: services),
                  const SizedBox(height: 14),
                  Text(
                    Copy.of(context).greet,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 30,
                      height: 1.2,
                      color: AppColors.gold,
                    ),
                  ),
                  ListenableBuilder(
                    listenable: services.profile,
                    builder: (context, _) {
                      final p = services.profile.profile;
                      return Text(
                        p.hasName
                            ? '${p.name}، ${Copy.of(context).greetSubtitle}'
                            : Copy.of(context).greetSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: AppColors.white,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  ListenableBuilder(
                    listenable: services.credits,
                    builder: (context, _) => UsageMeter(
                      credits: services.credits,
                      light: true,
                      onTap: () =>
                          Navigator.of(context).pushNamed(AppRoutes.plans),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SnapHero(),
                  const SizedBox(height: 12),
                  const _ExampleButton(),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SoftEntrance(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(Copy.of(context).quickTools),
                    const _QuickTools(),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SoftEntrance(
                index: 2,
                child: ListenableBuilder(
                  listenable: services.history,
                  builder: (context, _) {
                    final copy = Copy.of(context);
                    final empty = services.history.items.isEmpty;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionTitle(
                          copy.recentPosts,
                          actionLabel: empty ? null : copy.seeAll,
                          onAction: empty
                              ? null
                              : () => ShellScope.of(context).openTab(1),
                        ),
                        _RecentPosts(history: services.history),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One-shot fade and short rise. Sections are staggered, then stay put.
/// Nothing is wrapped in a pointer blocker, so taps work during the motion.
class SoftEntrance extends StatefulWidget {
  const SoftEntrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<SoftEntrance> createState() => _SoftEntranceState();
}

class _SoftEntranceState extends State<SoftEntrance>
    with SingleTickerProviderStateMixin {
  static const _step = Duration(milliseconds: 90);
  static const _length = Duration(milliseconds: 380);

  late final AnimationController _controller;
  Timer? _timer;
  var _armed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _length);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_armed) return;
    _armed = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    _timer = Timer(_step * widget.index, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 12),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        LogoBadge(onLongPress: () => _showServerDialog(context, services)),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            AppStrings.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 26,
              height: 1.1,
              color: AppColors.gold,
            ),
          ),
        ),
        Material(
          color: AppColors.navy,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.gold, width: 2.5),
          ),
          child: IconButton(
            tooltip: Copy.of(context).openSettings,
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ),
      ],
    );
  }
}

/// Hidden dev setting (long-press the logo): point the app at a hosted proxy
/// without rebuilding. Stored locally; never holds a Gemini key.
Future<void> _showServerDialog(BuildContext context, AppServices services) {
  final controller = TextEditingController(text: services.settings.baseUrl);
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      child: OutlineBox(
        color: AppColors.white,
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              AppStrings.serverSettings,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 20,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                hintText: AppStrings.serverSettingsHint,
                hintStyle: const TextStyle(fontSize: 12),
                filled: true,
                fillColor: AppColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: AppColors.gold,
                    width: 2.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ChunkyButton(
              label: AppStrings.save,
              variant: ChunkyVariant.gold,
              height: 48,
              onPressed: () async {
                await services.settings.setBaseUrl(controller.text);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 8),
            ChunkyButton(
              label: AppStrings.reset,
              variant: ChunkyVariant.white,
              height: 44,
              onPressed: () async {
                await services.settings.setBaseUrl(null);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _SnapHero extends StatelessWidget {
  const _SnapHero();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.snap),
      child: ViewfinderFrame(
        border: false,
        cornerInset: 0,
        armLength: 30,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
          child: Center(
            child: Column(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppColors.navy,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  Copy.of(context).snapAndPost,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 32,
                    height: 1.2,
                    color: AppColors.gold,
                  ),
                ),
                Text(
                  Copy.of(context).snapOutcome,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickTools extends StatelessWidget {
  const _QuickTools();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final settings = AppScope.of(context).settings;
    Future<void> pickVideo() async {
      final services = AppScope.of(context);
      try {
        final video = await services.images.pickVideo(ImageSource.gallery);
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
      settings.setAdDialect(code == 'en' ? 'en-US' : 'ar-SA');
      final msg = code == 'en'
          ? copy.languageSetForeign
          : copy.languageSetArabic;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }

    return Row(
      children: [
        _Tool(
          Icons.smart_display_outlined,
          copy.toolVideo,
          copy.toolVideoOutcome,
          () {
            pickVideo();
          },
        ),
        _Tool(
          Icons.record_voice_over_outlined,
          copy.toolArabic,
          copy.toolArabicOutcome,
          () => setLang('ar'),
          selected: settings.adDialect.startsWith('ar'),
        ),
        _Tool(
          Icons.translate_rounded,
          copy.toolForeign,
          copy.toolForeignOutcome,
          () => setLang('en'),
          selected: settings.adDialect.startsWith('en'),
        ),
      ],
    );
  }
}

class _ExampleButton extends StatelessWidget {
  const _ExampleButton();

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      key: const ValueKey('try-example'),
      label: Copy.of(context).tryExample,
      variant: ChunkyVariant.white,
      height: 48,
      onPressed: () => openExampleAd(context),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(
    this.icon,
    this.label,
    this.outcome,
    this.onTap, {
    this.selected = false,
  });
  final IconData icon;
  final String label;
  final String outcome;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: OutlineBox(
          padding: const EdgeInsets.symmetric(vertical: 12),
          radius: 16,
          color: selected ? AppColors.gold : AppColors.white,
          onTap: onTap,
          child: Column(
            children: [
              Icon(icon, size: 26),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                outcome,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentPosts extends StatelessWidget {
  const _RecentPosts({required this.history});
  final HistoryService history;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: history,
      builder: (context, _) {
        final items = history.items.take(2).toList();
        if (items.isEmpty) return const _EmptyPosts();
        return Column(
          children: [
            for (final e in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: RecentPostCard(entry: e),
              ),
          ],
        );
      },
    );
  }
}

class _EmptyPosts extends StatelessWidget {
  const _EmptyPosts();

  @override
  Widget build(BuildContext context) {
    return OutlineBox(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.photo_camera_outlined,
                color: AppColors.gold,
                size: 28,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              AppStrings.noPostsTitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            const SizedBox(height: 4),
            const Text(
              AppStrings.noPostsBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
            ),
            const SizedBox(height: 12),
            ChunkyButton(
              label: AppStrings.noPostsAction,
              height: 48,
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.snap),
            ),
          ],
        ),
      ),
    );
  }
}

