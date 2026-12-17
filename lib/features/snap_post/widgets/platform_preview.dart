import 'package:flutter/services.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:material_ui/material_ui.dart';

enum PreviewKind {
  snap(AppStrings.previewSnap),
  instagram(AppStrings.previewInstagram),
  tiktok(AppStrings.previewTiktok);

  const PreviewKind(this.label);
  final String label;

  static PreviewKind forPlatform(String platform) => switch (platform) {
    'snap' => PreviewKind.snap,
    'tiktok' => PreviewKind.tiktok,
    _ => PreviewKind.instagram,
  };
}

/// The post text split for the mockups: first line = headline, hashtags
/// pulled out, the rest = body.
class PostParts {
  const PostParts({
    required this.headline,
    required this.body,
    required this.hashtags,
  });

  final String headline;
  final String body;
  final List<String> hashtags;

  factory PostParts.parse(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      return const PostParts(headline: '', body: '', hashtags: []);
    }
    final tags = <String>[];
    final rest = <String>[];
    for (final line in lines.skip(1)) {
      final words = line.split(RegExp(r'\s+'));
      if (words.every((w) => w.startsWith('#'))) {
        tags.addAll(words);
      } else {
        rest.add(line);
      }
    }
    return PostParts(
      headline: lines.first,
      body: rest.join(' '),
      hashtags: tags,
    );
  }

  String get hashtagLine => hashtags.join(' ');
}

/// An original, simplified mockup of how the post could look on a platform.
/// No real logos or trademarks: generic shapes and icons only.
class PlatformPreview extends StatelessWidget {
  const PlatformPreview({
    super.key,
    required this.kind,
    required this.text,
    required this.shopName,
    this.imageBytes,
    this.logoBytes,
  });

  final PreviewKind kind;
  final String text;
  final String shopName;
  final Uint8List? imageBytes;
  final Uint8List? logoBytes;

  @override
  Widget build(BuildContext context) {
    final parts = PostParts.parse(text);
    return switch (kind) {
      PreviewKind.snap => _SnapStory(this, parts),
      PreviewKind.instagram => _InstaPost(this, parts),
      PreviewKind.tiktok => _TiktokCaption(this, parts),
    };
  }
}

Widget _photo(PlatformPreview p) {
  final img = p.imageBytes;
  if (img == null) {
    return Container(
      color: AppColors.navy,
      alignment: Alignment.center,
      child: const LogoBadge(size: 72),
    );
  }
  return Image.memory(
    img,
    fit: BoxFit.cover,
    gaplessPlayback: true,
    width: double.infinity,
    height: double.infinity,
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.p, {this.size = 34});
  final PlatformPreview p;
  final double size;

  @override
  Widget build(BuildContext context) {
    final logo = p.logoBytes;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.navy,
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: logo == null
          ? Icon(
              Icons.storefront_outlined,
              size: size * 0.55,
              color: AppColors.gold,
            )
          : Image.memory(logo, fit: BoxFit.cover),
    );
  }
}

Widget _frame(Widget child, {double? aspect}) {
  final inner = ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: aspect == null
        ? child
        : AspectRatio(aspectRatio: aspect, child: child),
  );
  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: AppColors.gold, width: 3),
    ),
    child: inner,
  );
}

const _shade = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0x00000000), Color(0xD90C234F)],
);

/// Story: full-bleed photo, a translucent caption strip, progress bar.
class _SnapStory extends StatelessWidget {
  const _SnapStory(this.p, this.parts);
  final PlatformPreview p;
  final PostParts parts;

  @override
  Widget build(BuildContext context) {
    return _frame(
      aspect: 9 / 14,
      Stack(
        fit: StackFit.expand,
        children: [
          _photo(p),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x990C234F), Color(0x000C234F)],
                ),
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: const LinearProgressIndicator(
                      value: .35,
                      minHeight: 3,
                      color: AppColors.white,
                      backgroundColor: Color(0x66FFFFFF),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _Avatar(p, size: 32),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          p.shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const Text(
                        AppStrings.justNow,
                        style: TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, 0.45),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: AppColors.navy.withValues(alpha: .72),
              child: Text(
                parts.headline,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  height: 1.4,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 12,
            left: 12,
            right: 12,
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.send_rounded, size: 18, color: AppColors.navy),
                  SizedBox(width: 6),
                  Text(
                    'أرسل إلى',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Feed post: header, square photo, action row, caption.
class _InstaPost extends StatelessWidget {
  const _InstaPost(this.p, this.parts);
  final PlatformPreview p;
  final PostParts parts;

  @override
  Widget build(BuildContext context) {
    final caption = [
      parts.headline,
      parts.body,
    ].where((e) => e.isNotEmpty).join(' — ');
    return _frame(
      Container(
        color: AppColors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  _Avatar(p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      p.shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const Icon(Icons.more_horiz_rounded),
                ],
              ),
            ),
            AspectRatio(aspectRatio: 1, child: _photo(p)),
            const Padding(
              padding: EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Row(
                children: [
                  Icon(Icons.favorite_border_rounded, size: 26),
                  SizedBox(width: 12),
                  Icon(Icons.chat_bubble_outline_rounded, size: 24),
                  SizedBox(width: 12),
                  Icon(Icons.send_outlined, size: 24),
                  Spacer(),
                  Icon(Icons.bookmark_border_rounded, size: 26),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${p.shopName} ',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        TextSpan(
                          text: caption,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                  if (parts.hashtags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      parts.hashtagLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Short-video feed: full-bleed photo, side actions, caption bottom-start.
class _TiktokCaption extends StatelessWidget {
  const _TiktokCaption(this.p, this.parts);
  final PlatformPreview p;
  final PostParts parts;

  @override
  Widget build(BuildContext context) {
    final caption = [
      parts.headline,
      parts.body,
    ].where((e) => e.isNotEmpty).join(' — ');
    Widget action(IconData icon, String n) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          Icon(icon, color: AppColors.white, size: 30),
          Text(
            n,
            style: const TextStyle(
              color: AppColors.white,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
    return _frame(
      aspect: 9 / 14,
      Stack(
        fit: StackFit.expand,
        children: [
          _photo(p),
          const DecoratedBox(decoration: BoxDecoration(gradient: _shade)),
          // Side actions (end side).
          PositionedDirectional(
            end: 10,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _Avatar(p, size: 44),
                ),
                action(Icons.favorite_rounded, '١٢٤'),
                action(Icons.chat_bubble_rounded, '٨'),
                action(Icons.reply_rounded, 'شارك'),
              ],
            ),
          ),
          // Caption (start side).
          PositionedDirectional(
            start: 12,
            end: 72,
            bottom: 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@${p.shopName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  caption,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                if (parts.hashtags.isNotEmpty)
                  Text(
                    parts.hashtagLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.music_note_rounded,
                      color: AppColors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${AppStrings.songNote} · ${p.shopName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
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
