import 'package:video_player/video_player.dart';

VideoPlayerController controllerForClip(String path) {
  final parsed = Uri.parse(path);
  final uri = parsed.hasScheme ? parsed : Uri.base.resolve(path);
  return VideoPlayerController.networkUrl(uri);
}
