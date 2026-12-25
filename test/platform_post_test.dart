import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/services/platform_targets.dart';

void main() {
  test('platform links open the app or site, not a published ad', () {
    const text = 'عنوان\n\nوصف الإعلان كامل';
    final byId = {for (final t in recentShareTargets) t.id: t};

    expect(recentShareTargets.map((t) => t.id), [
      'instagram',
      'tiktok',
      'haraj',
      'snap',
      'whatsapp',
    ]);

    final whatsapp = platformOpenUrl(byId['whatsapp']!, text);
    final uri = Uri.parse(whatsapp);
    expect(uri.host, 'api.whatsapp.com');
    expect(uri.path, '/send');
    expect(uri.queryParameters['text'], text);
    expect(whatsapp.contains('/p/'), isFalse);
    expect(whatsapp.contains('laqta'), isFalse);

    expect(
      platformOpenUrl(byId['instagram']!, text),
      'https://www.instagram.com/',
    );
    expect(platformOpenUrl(byId['tiktok']!, text), 'https://www.tiktok.com/');
    expect(platformOpenUrl(byId['haraj']!, text), 'https://haraj.com.sa/');
    expect(platformOpenUrl(byId['snap']!, text), 'https://www.snapchat.com/');

    for (final id in ['instagram', 'tiktok', 'haraj', 'snap']) {
      final url = platformOpenUrl(byId[id]!, text);
      expect(url.contains(text), isFalse, reason: id);
      expect(Uri.parse(url).queryParameters, isEmpty, reason: id);
    }
  });

  test('only apps whose share flow accepts a photo carry the image', () {
    final image = {
      for (final t in recentShareTargets) t.id: t.carriesImage,
    };
    expect(image['whatsapp'], isTrue);
    expect(image['instagram'], isTrue);
    expect(image['snap'], isTrue);
    expect(image['tiktok'], isFalse);
    expect(image['haraj'], isFalse);
  });
}