import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:laqta/shared/widgets/viewfinder_frame.dart';
import 'package:material_ui/material_ui.dart';

/// Three short swipe screens, shown on the very first launch only:
/// صوّر ← ينكتب إعلانك ← انشر. Skippable at any time.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;

  static const _count = 3;
  bool get _last => _page == _count - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final services = AppScope.of(context);
    final navigator = Navigator.of(context);
    await services.settings.setOnboardingDone();
    if (!services.auth.available && services.auth.needsLogin) {
      await services.auth.continueAsGuest();
    }
    navigator.pushReplacementNamed(
      services.auth.available && services.auth.needsLogin
          ? AppRoutes.login
          : services.settings.profilePromptDone
          ? AppRoutes.shell
          : AppRoutes.profileSetup,
    );
  }

  void _next() {
    if (_last) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
              child: Row(
                children: [
                  const LogoBadge(size: 40),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      Haptics.tap();
                      _finish();
                    },
                    child: const Text(
                      AppStrings.skip,
                      style: TextStyle(
                        color: AppColors.mutedOnNavy,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) {
                  Haptics.tap();
                  setState(() => _page = i);
                },
                children: const [
                  _Slide(index: 0, total: _count, visual: _CameraVisual()),
                  _Slide(index: 1, total: _count, visual: _AdVisual()),
                  _Slide(index: 2, total: _count, visual: _ShareVisual()),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _count; i++)
                        AnimatedContainer(
                          key: ValueKey('onboard-dot-$i'),
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          width: i == _page ? 28 : 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? AppColors.gold
                                : AppColors.gold.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.gold, width: 1.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ChunkyButton(
                    label: _last ? AppStrings.letsStart : AppStrings.next,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.index, required this.total, required this.visual});

  final int index;
  final int total;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 12),
              // The illustration is decoration: keep it at a fixed size even
              // with a huge system font, only the real text scales.
              MediaQuery.withNoTextScaling(child: visual),
              const SizedBox(height: 28),
              PriceTagChip(label: '${index + 1} من $total', dark: true),
              const SizedBox(height: 10),
              Text(
                AppStrings.onboardTitles[index],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 38,
                  height: 1.2,
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                AppStrings.onboardBodies[index],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  height: 1.6,
                  color: AppColors.white,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1 — a viewfinder with the camera.
class _CameraVisual extends StatelessWidget {
  const _CameraVisual();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      height: 190,
      child: ViewfinderFrame(
        border: false,
        cornerInset: 0,
        armLength: 38,
        child: Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.photo_camera_outlined,
              size: 48,
              color: AppColors.navy,
            ),
          ),
        ),
      ),
    );
  }
}

/// 2 — a tiny ad card being written.
class _AdVisual extends StatelessWidget {
  const _AdVisual();

  @override
  Widget build(BuildContext context) {
    Widget line(double w, {bool strong = false}) => Container(
      width: w,
      height: strong ? 12 : 8,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: strong ? AppColors.navy : AppColors.muted.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return SizedBox(
      width: 210,
      height: 190,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: 190,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.gold, width: 3),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                line(120, strong: true),
                line(150),
                line(130),
                line(90),
                const SizedBox(height: 4),
                const Wrap(
                  spacing: 6,
                  children: [
                    PriceTagChip(label: '#حراج'),
                    PriceTagChip(label: '١٨٠ ريال', dark: true),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.navy, width: 3),
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: AppColors.navy,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 3 — the platforms to post on.
class _ShareVisual extends StatelessWidget {
  const _ShareVisual();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.ios_share_rounded,
              size: 46,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 18),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              PriceTagChip(label: 'سناب', dot: true),
              PriceTagChip(label: 'تيك توك', dot: true),
              PriceTagChip(label: 'إنستقرام', dot: true),
              PriceTagChip(label: 'حراج', dot: true),
            ],
          ),
        ],
      ),
    );
  }
}
