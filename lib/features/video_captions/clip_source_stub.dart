import 'package:video_player/video_player.dart';

VideoPlayerController controllerForClip(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));
