/// Edit instructions returned by the video AI, plus the manual editor state.
class VideoEditPlan {
  const VideoEditPlan({
    this.hook = '',
    this.trimStart = 0,
    this.trimEnd = 0,
    this.speed = 1,
    this.filter = 'none',
    this.aspect = '9:16',
    this.rotation = 0,
    this.captions = const [],
  });

  final String hook;
  final double trimStart;
  final double trimEnd;
  final double speed;
  final String filter;
  final String aspect;
  final int rotation;
  final List<VideoCaption> captions;

  factory VideoEditPlan.fromJson(Object? raw) {
    if (raw is! Map) return const VideoEditPlan();
    final map = Map<String, dynamic>.from(raw);
    final caps = map['captions'];
    return VideoEditPlan(
      hook: (map['hook'] as String? ?? '').trim(),
      trimStart: (map['trimStart'] as num?)?.toDouble() ?? 0,
      trimEnd: (map['trimEnd'] as num?)?.toDouble() ?? 0,
      speed: (map['speed'] as num?)?.toDouble() ?? 1,
      filter: map['filter'] as String? ?? 'none',
      aspect: map['aspect'] as String? ?? '9:16',
      rotation: (map['rotation'] as num?)?.toInt() ?? 0,
      captions: caps is List
          ? [
              for (final c in caps)
                if (c is Map) VideoCaption.fromJson(Map<String, dynamic>.from(c)),
            ]
          : const [],
    );
  }
}

class VideoCaption {
  const VideoCaption({
    required this.text,
    required this.start,
    required this.end,
    this.position = 'bottom',
    this.color = 'gold',
  });

  final String text;
  final double start;
  final double end;
  final String position;
  final String color;

  factory VideoCaption.fromJson(Map<String, dynamic> json) => VideoCaption(
    text: (json['text'] as String? ?? '').trim(),
    start: (json['start'] as num?)?.toDouble() ?? 0,
    end: (json['end'] as num?)?.toDouble() ?? 0,
    position: json['position'] as String? ?? 'bottom',
    color: json['color'] as String? ?? 'gold',
  );
}
