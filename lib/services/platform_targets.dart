/// Where a saved ad can be handed to the owner to paste and post.
///
/// These are the platforms' own apps and home pages. None of them is a public
/// URL of an ad Laqta published — Laqta never publishes the post.
class PlatformTarget {
  const PlatformTarget({
    required this.id,
    required this.webUrl,
    required this.packages,
    required this.carriesImage,
  });

  final String id;

  /// Site to open when the app itself is not available. Not an ad permalink.
  final String webUrl;

  /// Android application ids, in preference order.
  final List<String> packages;

  /// True when that app's Android share intent can take the photo with the text.
  /// Web cannot attach a file to a specific site, so this is Android-only.
  final bool carriesImage;
}

/// Instagram, TikTok, Haraj, Snapchat, WhatsApp — the order shown under a card.
const recentShareTargets = <PlatformTarget>[
  PlatformTarget(
    id: 'instagram',
    webUrl: 'https://www.instagram.com/',
    packages: ['com.instagram.android'],
    carriesImage: true,
  ),
  PlatformTarget(
    id: 'tiktok',
    webUrl: 'https://www.tiktok.com/',
    packages: ['com.zhiliaoapp.musically', 'com.ss.android.ugc.trill'],
    // TikTok's share target expects a video, so we open the app and let the
    // owner paste the copied text. We do not pretend a photo was posted.
    carriesImage: false,
  ),
  PlatformTarget(
    id: 'haraj',
    webUrl: 'https://haraj.com.sa/',
    packages: ['com.haraj.app'],
    // Haraj has no share-into-a-new-listing intent we can rely on.
    carriesImage: false,
  ),
  PlatformTarget(
    id: 'snap',
    webUrl: 'https://www.snapchat.com/',
    packages: ['com.snapchat.android'],
    carriesImage: true,
  ),
  PlatformTarget(
    id: 'whatsapp',
    webUrl: 'https://api.whatsapp.com/send',
    packages: ['com.whatsapp', 'com.whatsapp.w4b'],
    carriesImage: true,
  ),
];

/// URL opened for [target]. WhatsApp's compose link carries the ad text as the
/// message body. The others stay on the platform home so we never invent a
/// link to a published ad.
String platformOpenUrl(PlatformTarget target, String text) {
  if (target.id != 'whatsapp') return target.webUrl;
  return 'https://api.whatsapp.com/send?text=${Uri.encodeComponent(text)}';
}

String imageMime(List<int> bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
    return 'image/jpeg';
  }
  return 'image/jpeg';
}
