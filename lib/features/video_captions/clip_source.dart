import 'package:laqta/features/video_captions/clip_source_stub.dart'
    if (dart.library.io) 'package:laqta/features/video_captions/clip_source_io.dart'
    if (dart.library.js_interop) 'package:laqta/features/video_captions/clip_source_web.dart'
    as impl;
import 'package:video_player/video_player.dart';

VideoPlayerController controllerForClip(String path) => impl.controllerForClip(path);
