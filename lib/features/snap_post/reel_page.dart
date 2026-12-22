import 'dart:typed_data';

import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/snap_post/reel_export.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:material_ui/material_ui.dart';

class ReelArgs {
  const ReelArgs({
    required this.image,
    required this.title,
    required this.price,
  });

  final Uint8List image;
  final String title;
  final String price;
}

/// 9:16 preview with a slow zoom, then a downloadable clip on the web.
class ReelPage extends StatefulWidget {
  const ReelPage({super.key, required this.args});

  final ReelArgs args;

  @override
  State<ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<ReelPage> with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  bool _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    if (!reelExportSupported) {
      setState(() {
        _note = Copy.of(context).pick(
          'تنزيل مقطع الريلز متاح من المتصفح.',
          'Reel download is available in the browser.',
        );
      });
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await exportProductReel(
        image: widget.args.image,
        title: widget.args.title,
        price: widget.args.price,
      );
      if (mounted) {
        setState(() {
          _note = Copy.of(context).pick('تم تنزيل المقطع', 'The clip was downloaded');
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _note = Copy.of(context).pick(
            'ما قدرنا نصدّر المقطع',
            'The clip could not be exported',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: LaqtaHeader(
        title: copy.pick('ريلز من صورة', 'Reel from a photo'),
        showBack: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Center(
            child: SizedBox(
              width: 240,
              height: 426,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AnimatedBuilder(
                  animation: _motion,
                  builder: (context, _) {
                    final t = _motion.value;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Transform.translate(
                          offset: Offset((t - 0.5) * 16, 0),
                          child: Transform.scale(
                            scale: 1 + t * 0.12,
                            child: Image.memory(
                              widget.args.image,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: double.infinity,
                            color: AppColors.navy.withValues(alpha: 0.72),
                            padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.args.title,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                if (widget.args.price.isNotEmpty)
                                  Text(
                                    widget.args.price,
                                    style: const TextStyle(
                                      color: AppColors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ChunkyButton(
            label: copy.pick('نزّل مقطع الريلز', 'Download reel'),
            busy: _busy,
            onPressed: _export,
          ),
          if (_note != null) ...[
            const SizedBox(height: 10),
            Text(
              _note!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}
