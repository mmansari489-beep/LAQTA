import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/ad_locale.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/features/video_captions/video_editor_page.dart';
import 'package:laqta/features/plans/out_of_credits_dialog.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/features/snap_post/ready_post_page.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/image_service.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/scan_line.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:laqta/shared/widgets/usage_meter.dart';
import 'package:laqta/shared/widgets/viewfinder_frame.dart';
import 'package:laqta/features/snap_post/studio_compose.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Phase 1, step 1: shoot/pick a photo, choose platform + tone, generate.
class SnapPage extends StatefulWidget {
  const SnapPage({super.key});

  @override
  State<SnapPage> createState() => _SnapPageState();
}

class _SnapPageState extends State<SnapPage> {
  PickedPhoto? _photo;
  String _platform = 'haraj';
  String _tone = 'saudi';
  String _language = 'ar-SA';
  String _currency = 'SAR';
  String _studio = '';
  String _niche = 'general';
  bool _seeded = false;
  bool _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final settings = AppScope.of(context).settings;
    _language = settings.adDialect;
    _currency = settings.adCurrency;
    _tone = settings.defaultTone;
  }

  Future<void> _pick(ImageSource source) async {
    final services = AppScope.of(context);
    try {
      final photo = await services.images.pick(source);
      if (photo == null || !mounted) return;
      setState(() {
        _photo = photo;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _pickVideo() async {
    final services = AppScope.of(context);
    try {
      final video = await services.images.pickVideo(ImageSource.gallery);
      if (video == null || !mounted) return;
      await Navigator.of(context).pushNamed(
        AppRoutes.editor,
        arguments: VideoEditorArgs(path: video.path, name: video.name),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _generate() async {
    final services = AppScope.of(context);
    final photo = _photo;
    if (photo == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(AppStrings.pickFirst)));
      return;
    }
    if (!services.credits.canAfford(CreditCosts.photoAd)) {
      await showOutOfCreditsDialog(context);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var image = photo.bytes;
      var mime = photo.mimeType;
      if (_studio.isNotEmpty && services.credits.plan.allowsStudio) {
        final bg = await rootBundle.load('assets/studio/$_studio.png');
        image = await composeOnStudio(photo.bytes, bg.buffer.asUint8List());
        mime = 'image/png';
      }
      final plan = services.credits.plan;
      final generated = await services.ads.generate(
        image: image,
        mimeType: mime,
        platform: _platform,
        tone: _tone,
        plan: plan,
        shop: plan.allowsStoreApply ? services.profile.shopJson : null,
        language: _language,
        currency: _currency,
        niche: plan.allowsNicheTemplates ? _niche : null,
      );
      final ad = GeneratedAd(
        title: generated.title,
        description: generated.description,
        hashtags: generated.hashtags,
        suggestedPrice: generated.suggestedPrice,
        bestTime: generated.bestTime,
        source: generated.source,
        currency: _currency,
      );
      await services.credits.consume(CreditCosts.photoAd);
      await services.settings.recordUse('photo', CreditCosts.photoAd);
      Haptics.success();
      final entry = await services.history.add(
        platform: _platform,
        tone: _tone,
        ad: ad,
        imageBytes: image,
      );
      if (!mounted) return;
      await Navigator.of(context).pushNamed(
        AppRoutes.post,
        arguments: ReadyPostArgs(
          ad: ad,
          platform: _platform,
          tone: _tone,
          imageBytes: image,
          niche: services.credits.plan.allowsNicheTemplates ? _niche : null,
          imagePath: photo.path,
          historyId: entry.id,
        ),
      );
    } on ApiException catch (e) {
      Haptics.warning();
      if (e.statusCode == 402) {
        // The server ledger says the balance ran out: sync and offer Plans.
        await services.refreshAccount();
        if (mounted) await showOutOfCreditsDialog(context);
        return;
      }
      if (mounted) setState(() => _error = e.message);
    } on Object {
      Haptics.warning();
      if (mounted) setState(() => _error = AppStrings.errServer);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final credits = AppScope.of(context).credits;
    return LaqtaScaffold(
      title: AppStrings.newPost,
      bottom: Container(
        color: AppColors.paper,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: credits,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ChunkyButton(
                  label: AppStrings.generateAd,
                  busy: _busy,
                  onPressed: _generate,
                ),
                const SizedBox(height: 6),
                UsageMeter(credits: credits),
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        children: [
          _PhotoFrame(photo: _photo?.bytes, busy: _busy, onPick: _pick),
          const SizedBox(height: 10),
          Center(
            child: TextButton.icon(
              onPressed: _busy ? null : _pickVideo,
              icon: const Icon(Icons.smart_display_outlined),
              label: Text(Copy.of(context).orVideo),
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle(AppStrings.whereToPost),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in platformIds.where((e) => e != 'laqta'))
                ChoiceTag(
                  label: platformLabel(id),
                  selected: _platform == id,
                  selectedColor: AppColors.navy,
                  selectedTextColor: AppColors.gold,
                  onTap: () => setState(() => _platform = id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SectionTitle(Copy.of(context).adLanguage),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in adDialects)
                ChoiceTag(
                  label: dialectLabel(id, english: Copy.of(context).english),
                  selected: _language == id,
                  onTap: () => setState(() => _language = id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SectionTitle(Copy.of(context).pick('العملة', 'Currency')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in adCurrencies)
                ChoiceTag(
                  label: id,
                  selected: _currency == id,
                  onTap: () => setState(() => _currency = id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionTitle(AppStrings.tone),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in toneIds)
                ChoiceTag(
                  label: toneLabel(id),
                  selected: _tone == id,
                  onTap: () => setState(() => _tone = id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          _StudioAndNiche(
            studio: _studio,
            niche: _niche,
            onStudio: (id) => setState(() => _studio = id),
            onNiche: (id) => setState(() => _niche = id),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            _ErrorCard(
              message: _error!,
              onRetry: _photo == null ? null : _generate,
            )
          else
            const OutlineBox(
              color: AppColors.gold,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.weWriteEverything,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          AppStrings.weWriteHint,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 10),
                  Icon(Icons.priority_high_rounded, size: 28),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({
    required this.photo,
    required this.busy,
    required this.onPick,
  });

  final Uint8List? photo;
  final bool busy;
  final Future<void> Function(ImageSource) onPick;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.02,
      child: ViewfinderFrame(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo != null)
              Image.memory(photo!, fit: BoxFit.contain, gaplessPlayback: true)
            else
              Container(
                color: AppColors.white,
                alignment: Alignment.center,
                padding: const EdgeInsets.only(bottom: 56),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_camera_outlined, size: 54),
                    SizedBox(height: 8),
                    Text(
                      AppStrings.tapToStart,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            if (busy) ...[
              Container(color: AppColors.navy.withValues(alpha: 0.62)),
              const ScanLine(),
              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppStrings.generating,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: AppColors.gold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        AppStrings.generatingHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Row(
                children: [
                  Expanded(
                    child: _PickButton(
                      label: photo == null ? 'صوّر' : AppStrings.retake,
                      icon: Icons.photo_camera_outlined,
                      onTap: busy ? null : () => onPick(ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PickButton(
                      label: AppStrings.fromGallery,
                      icon: Icons.photo_library_outlined,
                      onTap: busy ? null : () => onPick(ImageSource.gallery),
                    ),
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

class _PickButton extends StatelessWidget {
  const _PickButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.navy,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 17, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return OutlineBox(
      color: AppColors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 10),
            ChunkyButton(
              label: AppStrings.retry,
              height: 44,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

class _StudioAndNiche extends StatelessWidget {
  const _StudioAndNiche({
    required this.studio,
    required this.niche,
    required this.onStudio,
    required this.onNiche,
  });

  final String studio;
  final String niche;
  final ValueChanged<String> onStudio;
  final ValueChanged<String> onNiche;

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final plan = AppScope.of(context).credits.plan;
    final studios = [
      ('white', copy.pick('أبيض استوديو', 'Studio white')),
      ('marble', copy.pick('رخام فاخر', 'Marble')),
      ('wood', copy.pick('خشب دافئ', 'Warm wood')),
      ('dark', copy.pick('داكن فخم', 'Dark studio')),
    ];
    final niches = [
      ('cars', copy.pick('السيارات', 'Cars')),
      ('electronics', copy.pick('الإلكترونيات', 'Electronics')),
      ('realestate', copy.pick('العقار', 'Real estate')),
      ('birds', copy.pick('العام والطيور', 'General / birds')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(copy.studioTitle),
        if (!plan.allowsStudio)
          Text(copy.studioLock, style: const TextStyle(fontWeight: FontWeight.w700))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in studios)
                ChoiceTag(
                  label: item.$2,
                  selected: studio == item.$1,
                  onTap: () => onStudio(studio == item.$1 ? '' : item.$1),
                ),
            ],
          ),
        const SizedBox(height: 16),
        SectionTitle(copy.nicheTitle),
        if (!plan.allowsNicheTemplates)
          Text(copy.nicheLock, style: const TextStyle(fontWeight: FontWeight.w700))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in niches)
                ChoiceTag(
                  label: item.$2,
                  selected: niche == item.$1,
                  onTap: () => onNiche(item.$1),
                ),
            ],
          ),
      ],
    );
  }
}
