import 'dart:typed_data';

import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/snap_post/ready_post_page.dart';
import 'package:laqta/services/history_service.dart';
import 'package:laqta/services/platform_post.dart';
import 'package:laqta/services/platform_targets.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';

/// One saved ad: a tall photo, the full title and description, then actions.
class RecentPostCard extends StatelessWidget {
  const RecentPostCard({super.key, required this.entry});

  final HistoryEntry entry;

  void _open(BuildContext context) {
    final preview = entry.previewBytes;
    Navigator.of(context).pushNamed(
      AppRoutes.post,
      arguments: ReadyPostArgs(
        ad: entry.ad,
        platform: entry.platform,
        tone: entry.tone,
        imageBytes: preview,
        historyId: entry.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = entry.previewBytes;
    final description = entry.ad.description.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlineBox(
          color: AppColors.white,
          radius: 20,
          padding: EdgeInsets.zero,
          onTap: () => _open(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AdPhoto(bytes: preview),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.ad.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        height: 1.35,
                        color: AppColors.navy,
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        description,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          height: 1.5,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        PriceTagChip(label: platformLabel(entry.platform)),
                        Text(
                          timeAgoAr(entry.createdAt),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ChunkyButton(
          key: ValueKey('open-ad-${entry.id}'),
          label: AppStrings.openSavedAd,
          height: 48,
          onPressed: () => _open(context),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final target in recentShareTargets)
              ChoiceTag(
                key: ValueKey('share-${entry.id}-${target.id}'),
                label: platformLabel(target.id),
                onTap: () => shareSavedAd(
                  context,
                  target: target,
                  text: entry.ad.toShareText(),
                  imageBytes: preview,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Portrait photo. A small history thumbnail is cover-fit inside the frame
/// so it is cropped, not stretched. A missing photo keeps the navy and gold.
class _AdPhoto extends StatelessWidget {
  const _AdPhoto({required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: ColoredBox(
        color: AppColors.navy,
        child: bytes == null
            ? const Center(
                child: Icon(
                  Icons.photo_outlined,
                  color: AppColors.gold,
                  size: 42,
                ),
              )
            : Image.memory(
                bytes!,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Icon(
                    Icons.photo_outlined,
                    color: AppColors.gold,
                    size: 42,
                  ),
                ),
              ),
      ),
    );
  }
}
