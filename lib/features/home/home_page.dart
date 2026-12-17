import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/snap_post/ready_post_page.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/history_service.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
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
        // Navy hero (dominant surface).
        Container(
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
                const Text(
                  AppStrings.greet,
                  style: TextStyle(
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
                          ? '${p.name}، ${AppStrings.greetSubtitle}'
                          : AppStrings.greetSubtitle,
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
                  builder: (context, _) => UsesPill(
                    label: creditBalanceText(services.credits.balance),
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.plans),
                  ),
                ),
                const SizedBox(height: 16),
                const _SnapHero(),
              ],
            ),
          ),
        ),
        // Paper body.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListenableBuilder(
                listenable: services.profile,
                builder: (context, _) => services.profile.hasProfile
                    ? const SizedBox.shrink()
                    : const Padding(
                        padding: EdgeInsets.only(bottom: 20),
                        child: _ShopNudge(),
                      ),
              ),
              const SectionTitle(AppStrings.quickTools),
              const _QuickTools(),
              const SizedBox(height: 18),
              const _IdeaCard(),
              const SizedBox(height: 18),
              SectionTitle(AppStrings.recentPosts),
              _RecentPosts(history: services.history),
            ],
          ),
        ),
      ],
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
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.appName,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 26,
                height: 1.1,
                color: AppColors.gold,
              ),
            ),
            Text(
              'LAQTA',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 11,
                color: AppColors.mutedOnNavy,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
        const Spacer(),
        Material(
          color: AppColors.navy,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.gold, width: 2.5),
          ),
          child: IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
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
                const Text(
                  AppStrings.snapAndPost,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 32,
                    height: 1.2,
                    color: AppColors.gold,
                  ),
                ),
                const Text(
                  AppStrings.snapAndPostHint,
                  style: TextStyle(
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
    void soon() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.comingPhase3)));
    return Row(
      children: [
        _Tool(
          Icons.smart_display_outlined,
          AppStrings.toolCaptions,
          () => Navigator.of(context).pushNamed(AppRoutes.editor),
        ),
        _Tool(Icons.mic_none_rounded, AppStrings.toolVoice, soon),
        _Tool(Icons.image_outlined, AppStrings.toolBg, soon),
        _Tool(Icons.grid_view_rounded, AppStrings.toolTemplates, soon),
      ],
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: OutlineBox(
          padding: const EdgeInsets.symmetric(vertical: 12),
          radius: 16,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.gold,
          width: AppColors.outlineWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, size: 16, color: AppColors.gold),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  AppStrings.ideaToday,
                  style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            AppStrings.ideaBody,
            style: TextStyle(
              color: AppColors.white,
              fontWeight: FontWeight.w800,
              fontSize: 17,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChunkyButton(
                label: AppStrings.startClip,
                height: 44,
                expanded: false,
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.editor),
              ),
              const Text(
                AppStrings.bestTime,
                style: TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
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
        final items = history.items.take(5).toList();
        if (items.isEmpty) return const _EmptyPosts();
        return Column(
          children: [
            for (final e in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _RecentTile(entry: e),
              ),
          ],
        );
      },
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.entry});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final thumb = entry.thumbBytes;
    return OutlineBox(
      color: AppColors.white,
      radius: 16,
      padding: const EdgeInsets.all(8),
      onTap: () => Navigator.of(context).pushNamed(
        AppRoutes.post,
        arguments: ReadyPostArgs(
          ad: entry.ad,
          platform: entry.platform,
          tone: entry.tone,
          imageBytes: thumb,
          historyId: entry.id,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: thumb == null
                ? const Icon(Icons.photo_outlined)
                : Image.memory(thumb, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.ad.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    PriceTagChip(label: platformLabel(entry.platform)),
                    const SizedBox(width: 8),
                    Text(
                      timeAgoAr(entry.createdAt),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Friendly empty state for «آخر منشوراتك».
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

/// Nudge to fill «محلي» when the profile is still empty.
class _ShopNudge extends StatelessWidget {
  const _ShopNudge();

  @override
  Widget build(BuildContext context) {
    return OutlineBox(
      color: AppColors.gold,
      radius: 20,
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.profile),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.storefront_outlined, color: AppColors.gold),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.profileSetupTitle,
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                Text(
                  AppStrings.profileEmptyBody,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded),
        ],
      ),
    );
  }
}
