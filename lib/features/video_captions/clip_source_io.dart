import 'dart:io';

import 'package:video_player/video_player.dart';

VideoPlayerController controllerForClip(String path) {
  final uri = Uri.parse(path);
  if (uri.hasScheme && uri.scheme != 'file') {
    return VideoPlayerController.networkUrl(uri);
  }
  return VideoPlayerController.file(File(uri.scheme == 'file' ? uri.toFilePath() : path));
}
