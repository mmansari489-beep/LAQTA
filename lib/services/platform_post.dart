import 'package:flutter/services.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/services/platform_handoff.dart';
import 'package:laqta/services/platform_targets.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:material_ui/material_ui.dart';

/// Copies [text], then opens [target] so the owner can paste and post there.
///
/// Laqta does not publish the ad. On Android the photo is included only when
/// that app's share intent accepts one. On the web the photo cannot ride along;
/// WhatsApp still receives the text in its compose link, and the other buttons
/// open the platform home after the text is copied.
Future<void> shareSavedAd(
  BuildContext context, {
  required PlatformTarget target,
  required String text,
  Uint8List? imageBytes,
}) async {
  // Start the handoff before the clipboard await so a web popup stays tied
  // to the tap. Android work happens on the method channel either way.
  final opening = handoffPlatform(
    target: target,
    text: text,
    imageBytes: imageBytes,
  );
  var copied = false;
  try {
    await Clipboard.setData(ClipboardData(text: text));
    copied = true;
    Haptics.success();
  } on Object {
    Haptics.warning();
  }
  await opening;
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(copied ? AppStrings.copiedPaste : AppStrings.shareFailed),
    ),
  );
}
