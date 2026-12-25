import 'package:flutter/services.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/ad_locale.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/features/snap_post/reel_page.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/plans/out_of_credits_dialog.dart';
import 'package:laqta/features/plans/plan_tier.dart';
import 'package:laqta/features/snap_post/models/generated_ad.dart';
import 'package:laqta/features/snap_post/widgets/platform_preview.dart';
import 'package:laqta/services/ad_service.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/laqta_text_field.dart';
import 'package:laqta/shared/widgets/scan_line.dart';
import 'package:laqta/shared/widgets/laqta_watermark.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

class ReadyPostArgs {
  const ReadyPostArgs({
    required this.ad,
    required this.platform,
    required this.tone,
    this.imageBytes,
    this.imagePath,
    this.historyId,
    this.niche,
  });

  final GeneratedAd ad;
  final String platform;
  final String tone;

  /// Full photo (fresh result) or thumbnail (opened from history).
  final Uint8List? imageBytes;

  /// File path of the compressed photo, used to attach it when sharing.
  final String? imagePath;
  final String? historyId;
  final String? niche;
}

class ReadyPostPage extends StatefulWidget {
  const ReadyPostPage({super.key, required this.args});

  final ReadyPostArgs args;

  @override
  State<ReadyPostPage> createState() => _ReadyPostPageState();
}

class _ReadyPostPageState extends State<ReadyPostPage> {
  late GeneratedAd _ad;
  late String _baseDescription;
  late final TextEditingController _text;
  late final TextEditingController _price;
  late final TextEditingController _details;
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _highlights;
  late PreviewKind _preview;
  bool _storeApplied = false;
  EditInstruction? _editing;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ad = widget.args.ad;
    _baseDescription = _ad.description;
    _price = TextEditingController(text: _ad.suggestedPrice?.toString() ?? '');
    _details = TextEditingController();
    _title = TextEditingController(text: _ad.title);
    _description = TextEditingController(text: _ad.description);
    _highlights = TextEditingController(text: _ad.hashtags.join(' '));
    _text = TextEditingController(text: _ad.toShareText());
    _preview = PreviewKind.forPlatform(widget.args.platform);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_storeApplied) return;
    _storeApplied = true;
    final services = AppScope.of(context);
    if (!services.credits.plan.allowsStoreApply) return;
    final profile = services.profile.profile;
    final bits = [
      if (profile.name.trim().isNotEmpty) profile.name.trim(),
      if (profile.tagline.trim().isNotEmpty) profile.tagline.trim(),
      if (profile.phone.trim().isNotEmpty) profile.phone.trim(),
    ];
    if (bits.isEmpty) return;
    final line = bits.join(' · ');
    if (_baseDescription.contains(line)) return;
    _baseDescription = '$_baseDescription\n$line';
    _ad = GeneratedAd(
      title: _ad.title,
      description: _baseDescription,
      hashtags: _ad.hashtags,
      suggestedPrice: _ad.suggestedPrice,
      bestTime: _ad.bestTime,
      source: _ad.source,
      currency: _ad.currency,
    );
    _text.text = _ad.toShareText();
  }

  @override
  void dispose() {
    _text.dispose();
    _price.dispose();
    _details.dispose();
    _title.dispose();
    _description.dispose();
    _highlights.dispose();
    super.dispose();
  }

  void _rewriteShareText() {
    final digits = _price.text.replaceAll(RegExp(r'[^0-9]'), '');
    final price = int.tryParse(digits);
    final extra = _details.text.trim();
    final next = GeneratedAd(
      title: _ad.title,
      description: extra.isEmpty ? _baseDescription : '$_baseDescription\n$extra',
      hashtags: _ad.hashtags,
      suggestedPrice: price,
      bestTime: _ad.bestTime,
      source: _ad.source,
      currency: _ad.currency,
    );
    _text.text = next.toShareText();
    setState(() => _ad = next);
  }

  /// What gets copied / shared: the (possibly hand-edited) text field.
  String get _postText {
    final t = _text.text.trim();
    return t.isEmpty ? _ad.toShareText() : t;
  }

  Future<void> _saveEdits() async {
    final tags = _highlights.text
        .split(RegExp(r'[\s,]+'))
        .map((t) => t.replaceAll('#', '').trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final digits = _price.text.replaceAll(RegExp(r'[^0-9]'), '');
    final next = GeneratedAd(
      title: _title.text.trim().isEmpty ? _ad.title : _title.text.trim(),
      description: _description.text.trim().isEmpty
          ? _ad.description
          : _description.text.trim(),
      hashtags: tags,
      suggestedPrice: int.tryParse(digits),
      bestTime: _ad.bestTime,
      source: _ad.source,
      currency: _ad.currency,
    );
    final id = widget.args.historyId;
    if (id != null) {
      await AppScope.of(context).history.updateAd(id, next);
    }
    if (!mounted) return;
    setState(() {
      _ad = next;
      _baseDescription = next.description;
      _text.text = next.toShareText();
    });
    _snack(Copy.of(context).pick('انحفظ التعديل', 'Changes saved'));
  }

  void _openReel() {
    final image = widget.args.imageBytes;
    if (image == null) return;
    final price = _ad.suggestedPrice == null
        ? ''
        : priceLine(
            _ad.suggestedPrice!,
            _ad.currency,
            english: Copy.of(context).english,
          );
    Navigator.of(context).pushNamed(
      AppRoutes.reel,
      arguments: ReelArgs(image: image, title: _ad.title, price: price),
    );
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _postText));
    Haptics.success();
    if (!mounted) return;
    _snack(AppStrings.copied);
  }

  Future<void> _share() async {
    try {
      final path = widget.args.imagePath;
      await SharePlus.instance.share(
        ShareParams(
          text: _postText,
          subject: _ad.title,
          files: path == null ? null : [XFile(path)],
        ),
      );
    } on Object {
      Haptics.warning();
      if (mounted) _snack(AppStrings.shareFailed);
    }
  }

  Future<void> _edit(EditInstruction instruction) async {
    if (_editing != null) return;
    final services = AppScope.of(context);
    if (!services.credits.canAfford(CreditCosts.quickEdit)) {
      await showOutOfCreditsDialog(context);
      return;
    }
    setState(() {
      _editing = instruction;
      _error = null;
    });
    try {
      final next = await services.ads.edit(
        previous: _ad,
        instruction: instruction,
        platform: widget.args.platform,
        tone: widget.args.tone,
        plan: services.credits.plan,
      );
      await services.credits.consume(CreditCosts.quickEdit);
      final id = widget.args.historyId;
      if (id != null) await services.history.updateAd(id, next);
      Haptics.success();
      if (mounted) {
        setState(() {
          _ad = next;
          _baseDescription = next.description;
          _price.text = next.suggestedPrice?.toString() ?? '';
          _details.clear();
          _text.text = next.toShareText();
        });
      }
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
      if (mounted) setState(() => _editing = null);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final busy = _editing != null;
    final profile = services.profile.profile;
    return LaqtaScaffold(
      title: 'ل${platformLabel(widget.args.platform)}',
      kicker: AppStrings.adReady,
      bottom: Container(
        color: AppColors.paper,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ChunkyButton(
                      label: AppStrings.copyText,
                      icon: Icons.copy_rounded,
                      onPressed: _copy,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChunkyButton(
                      label: AppStrings.shareNow,
                      icon: Icons.ios_share_rounded,
                      variant: ChunkyVariant.navy,
                      onPressed: _share,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.args.ad.source == 'example')
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  Copy.of(context).exampleBanner,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            if ((widget.args.niche ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  widget.args.niche!,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            // Preview header: title + the AI level of the current plan.
            Row(
              children: [
                const Expanded(
                  child: Text(
                    AppStrings.previewTitle,
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                ),
                ListenableBuilder(
                  listenable: services.credits,
                  builder: (context, _) => PriceTagChip(
                    label: aiLevelLabel(services.credits.plan),
                    dot: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in PreviewKind.values)
                  ChoiceTag(
                    label: k.label,
                    selected: _preview == k,
                    selectedColor: AppColors.navy,
                    selectedTextColor: AppColors.gold,
                    onTap: () => setState(() => _preview = k),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Stack(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      child: KeyedSubtree(
                        key: ValueKey(_preview),
                        child: ListenableBuilder(
                          listenable: _text,
                          builder: (context, _) => PlatformPreview(
                            kind: _preview,
                            text: _postText,
                            shopName: services.credits.plan.allowsStoreApply &&
                                    profile.hasName
                                ? profile.name
                                : AppStrings.yourShop,
                            imageBytes: widget.args.imageBytes,
                            logoBytes: profile.logoBytes,
                          ),
                        ),
                      ),
                    ),
                    if (services.credits.plan == PlanTier.free)
                      const PositionedDirectional(
                        top: 12,
                        start: 12,
                        child: LaqtaWatermark(),
                      ),
                    if (busy)
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            color: AppColors.navy.withValues(alpha: .35),
                            child: const Stack(
                              fit: StackFit.expand,
                              children: [ScanLine()],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              AppStrings.previewNote,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 20),
            LaqtaTextField(
              controller: _title,
              label: Copy.of(context).pick('العنوان', 'Title'),
            ),
            const SizedBox(height: 10),
            LaqtaTextField(
              controller: _description,
              label: Copy.of(context).pick('الوصف', 'Description'),
              minLines: 3,
              maxLines: 6,
            ),
            const SizedBox(height: 10),
            LaqtaTextField(
              controller: _highlights,
              label: Copy.of(context).pick('أبرز النقاط والهاشتاقات', 'Highlights and hashtags'),
            ),
            const SizedBox(height: 10),
            ChunkyButton(
              label: Copy.of(context).pick('احفظ التعديل', 'Save changes'),
              height: 46,
              onPressed: _saveEdits,
            ),
            if (widget.args.imageBytes != null) ...[
              const SizedBox(height: 8),
              ChunkyButton(
                label: Copy.of(context).pick('اصنع ريلز من الصورة', 'Make a reel from the photo'),
                variant: ChunkyVariant.navy,
                height: 46,
                onPressed: _openReel,
              ),
            ],
            const SizedBox(height: 16),
            const SectionTitle(AppStrings.postText),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: busy ? 0.4 : 1,
              child: LaqtaTextField(
                key: const ValueKey('post-text'),
                controller: _text,
                hint: AppStrings.postTextHint,
                minLines: 6,
                maxLines: 14,
                keyboardType: TextInputType.multiline,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              AppStrings.editedNote,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 140,
                  child: LaqtaTextField(
                    controller: _price,
                    label: AppStrings.suggestedPrice,
                    hint: '0',
                    keyboardType: TextInputType.number,
                    ltr: true,
                    onChanged: (_) => _rewriteShareText(),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: LaqtaTextField(
                    controller: _details,
                    label: Copy.of(context).pick('تفاصيل إضافية', 'Extra details'),
                    hint: Copy.of(context).pick('لون، حالة، مقاس', 'Color, condition, size'),
                    onChanged: (_) => _rewriteShareText(),
                  ),
                ),
                if (_ad.bestTime != null)
                  PriceTagChip(
                    label: '${AppStrings.bestTimeShort} · ${_ad.bestTime}',
                    dot: true,
                  ),
              ],
            ),
            if (_ad.isDemo) ...[
              const SizedBox(height: 10),
              const Text(
                AppStrings.demoBadge,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted,
                ),
              ),
            ],
            const SizedBox(height: 20),
            const SectionTitle(AppStrings.tweak),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _EditChip(
                  AppStrings.shorter,
                  EditInstruction.shorter,
                  _editing,
                  _edit,
                ),
                _EditChip(
                  AppStrings.stronger,
                  EditInstruction.stronger,
                  _editing,
                  _edit,
                ),
                _EditChip(
                  AppStrings.funnier,
                  EditInstruction.funnier,
                  _editing,
                  _edit,
                ),
                _EditChip(
                  AppStrings.inEnglish,
                  EditInstruction.english,
                  _editing,
                  _edit,
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              AppStrings.tweakCost,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
            if (busy) ...[
              const SizedBox(height: 12),
              const Text(
                AppStrings.editing,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              OutlineBox(
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditChip extends StatelessWidget {
  const _EditChip(this.label, this.instruction, this.active, this.onEdit);

  final String label;
  final EditInstruction instruction;
  final EditInstruction? active;
  final Future<void> Function(EditInstruction) onEdit;

  @override
  Widget build(BuildContext context) {
    return ChoiceTag(
      label: label,
      selected: active == instruction,
      busy: active != null,
      onTap: () => onEdit(instruction),
    );
  }
}
