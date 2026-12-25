import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/services/api_client.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/shared/haptics.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/laqta_text_field.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';

/// «محلي»: shop name, city, phone/WhatsApp, optional logo and activity.
/// [setup] = shown once after onboarding, with a skip button.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.setup = false});

  final bool setup;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _name;
  late final TextEditingController _city;
  late final TextEditingController _phone;
  late final TextEditingController _tagline;
  String _activity = '';
  String? _logo;
  bool _loaded = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final p = AppScope.of(context).profile.profile;
    _name = TextEditingController(text: p.name);
    _city = TextEditingController(text: p.city);
    _phone = TextEditingController(text: p.phone);
    _tagline = TextEditingController(text: p.tagline);
    _activity = p.activity;
    _logo = p.logoBase64;
  }

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _phone.dispose();
    _tagline.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final services = AppScope.of(context);
    try {
      final photo = await services.images.pick(ImageSource.gallery, side: 320);
      if (photo == null || !mounted) return;
      setState(() {
        _logo = base64Encode(photo.bytes);
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _leave() async {
    final services = AppScope.of(context);
    final navigator = Navigator.of(context);
    if (widget.setup) {
      await services.settings.setProfilePromptDone();
      navigator.pushReplacementNamed(AppRoutes.shell);
    } else {
      navigator.pop();
    }
  }

  Future<void> _save() async {
    final services = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await services.profile.save(
      ShopProfile(
        name: _name.text,
        city: _city.text,
        phone: _phone.text,
        activity: _activity,
        tagline: _tagline.text,
        logoBase64: _logo,
      ),
    );
    Haptics.success();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.profileSaved)));
    if (mounted) await _leave();
  }

  @override
  Widget build(BuildContext context) {
    final logoBytes = _logo == null
        ? null
        : ShopProfile(logoBase64: _logo).logoBytes;
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: LaqtaHeader(
        title: widget.setup
            ? AppStrings.profileSetupTitle
            : AppStrings.profileTitle,
        showBack: !widget.setup,
      ),
      bottomNavigationBar: Container(
        color: AppColors.paper,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChunkyButton(label: AppStrings.save, onPressed: _save),
              if (widget.setup) ...[
                const SizedBox(height: 8),
                ChunkyButton(
                  label: AppStrings.skip,
                  variant: ChunkyVariant.white,
                  height: 48,
                  onPressed: _leave,
                ),
              ],
            ],
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          children: [
            if (widget.setup)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                  AppStrings.profileSetupSub,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    height: 1.55,
                  ),
                ),
              ),
            LaqtaTextField(
              controller: _name,
              label: AppStrings.shopName,
              hint: AppStrings.shopNameHint,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            LaqtaTextField(
              controller: _city,
              label: AppStrings.shopCity,
              hint: AppStrings.shopCityHint,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            LaqtaTextField(
              controller: _phone,
              label: AppStrings.shopPhone,
              hint: AppStrings.shopPhoneHint,
              keyboardType: TextInputType.phone,
              ltr: true,
            ),
            const SizedBox(height: 14),
            LaqtaTextField(
              controller: _tagline,
              label: Copy.of(context).pick('سطر تعريفي', 'Tagline'),
              hint: Copy.of(context).pick('اختياري', 'Optional'),
            ),
            if (!AppScope.of(context).credits.plan.allowsStoreApply)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  Copy.of(context).storeApplyNote,
                  style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4),
                ),
              ),
            const SectionTitle(AppStrings.shopActivity),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in shopActivities)
                  ChoiceTag(
                    label: a,
                    selected: _activity == a,
                    selectedColor: AppColors.navy,
                    selectedTextColor: AppColors.gold,
                    onTap: () =>
                        setState(() => _activity = _activity == a ? '' : a),
                  ),
              ],
            ),
            const SectionTitle(AppStrings.shopLogo),
            OutlineBox(
              radius: 18,
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.gold, width: 2.5),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: logoBytes == null
                        ? const Icon(
                            Icons.storefront_outlined,
                            color: AppColors.gold,
                            size: 30,
                          )
                        : Image.memory(logoBytes, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ChunkyButton(
                          label: logoBytes == null
                              ? AppStrings.pickLogo
                              : AppStrings.changeLogo,
                          variant: ChunkyVariant.navy,
                          height: 44,
                          icon: Icons.photo_library_outlined,
                          onPressed: _pickLogo,
                        ),
                        if (logoBytes != null)
                          TextButton(
                            onPressed: () => setState(() => _logo = null),
                            child: const Text(
                              AppStrings.removeLogo,
                              style: TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Text(
              AppStrings.profileHint,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
