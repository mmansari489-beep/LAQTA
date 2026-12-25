import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/features/settings/legal_open.dart';
import 'package:laqta/core/l10n/ad_locale.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/account/account_page.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/settings_service.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/laqta_header.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:material_ui/material_ui.dart';

enum SettingsSection { account, store, ads, app, help, privacy, terms }

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.section});

  final SettingsSection? section;

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final title = switch (section) {
      null => copy.settingsTitle,
      SettingsSection.account => copy.settingsAccount,
      SettingsSection.store => copy.settingsStore,
      SettingsSection.ads => copy.settingsAds,
      SettingsSection.app => copy.settingsApp,
      SettingsSection.help => copy.settingsHelp,
      SettingsSection.privacy => copy.privacyTitle,
      SettingsSection.terms => copy.termsTitle,
    };
    return LaqtaScaffold(
      title: title,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          switch (section) {
            null => const _MainMenu(),
            SettingsSection.account => const _AccountSection(),
            SettingsSection.store => const _StoreSection(),
            SettingsSection.ads => const _AdsSection(),
            SettingsSection.app => const _AppSection(),
            SettingsSection.help => const _HelpSection(),
            SettingsSection.privacy => _TextBlock(copy.privacyBody),
            SettingsSection.terms => _TextBlock(copy.termsBody),
          },
        ],
      ),
    );
  }
}

class _MainMenu extends StatelessWidget {
  const _MainMenu();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    void open(SettingsSection section) {
      Navigator.of(context).pushNamed(AppRoutes.settings, arguments: section);
    }

    return Column(
      children: [
        _Entry(
          Icons.person_outline_rounded,
          copy.settingsAccount,
          copy.settingsAccountSub,
          () => open(SettingsSection.account),
          rtl: rtl,
        ),
        _Entry(
          Icons.storefront_outlined,
          copy.settingsStore,
          copy.settingsStoreSub,
          () => open(SettingsSection.store),
          rtl: rtl,
        ),
        _Entry(
          Icons.campaign_outlined,
          copy.settingsAds,
          copy.settingsAdsSub,
          () => open(SettingsSection.ads),
          rtl: rtl,
        ),
        _Entry(
          Icons.phone_iphone_rounded,
          copy.settingsApp,
          copy.settingsAppSub,
          () => open(SettingsSection.app),
          rtl: rtl,
        ),
        _Entry(
          Icons.help_outline_rounded,
          copy.settingsHelp,
          copy.settingsHelpSub,
          () => open(SettingsSection.help),
          rtl: rtl,
        ),
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry(this.icon, this.title, this.subtitle, this.onTap, {required this.rtl});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlineBox(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

class _AccountSection extends StatelessWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final services = AppScope.of(context);
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final uses = services.settings.usage;
        final signedIn = services.auth.isSignedIn;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlineBox(
              child: Text(
                signedIn
                    ? '${AppStrings.signedInAs} ${services.auth.user?.label ?? ''}'
                    : AppStrings.guestMode,
                style: const TextStyle(fontWeight: FontWeight.w800, height: 1.4),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              copy.usageHistory,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            const SizedBox(height: 8),
            if (uses.isEmpty)
              OutlineBox(child: Text(copy.usageEmpty))
            else
              for (final use in uses) _UseRow(copy: copy, use: use),
            const SizedBox(height: 28),
            DeleteAccountButton(signedIn: signedIn),
          ],
        );
      },
    );
  }
}

class _UseRow extends StatelessWidget {
  const _UseRow({required this.copy, required this.use});
  final Copy copy;
  final PointsUse use;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlineBox(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                copy.useLabel(use.kind),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreSection extends StatefulWidget {
  const _StoreSection();

  @override
  State<_StoreSection> createState() => _StoreSectionState();
}

class _StoreSectionState extends State<_StoreSection> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  var _filled = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _phone = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final p = AppScope.of(context).profile.profile;
    _name.text = p.name;
    _phone.text = p.phone;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(copy.storeName, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: _name,
          decoration: _field(copy.storeName),
        ),
        const SizedBox(height: 14),
        Text(copy.storePhone, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: _field(copy.storePhone),
        ),
        const SizedBox(height: 16),
        ChunkyButton(
          label: copy.save,
          height: 48,
          onPressed: () async {
            final profile = AppScope.of(context).profile;
            await profile.save(
              profile.profile.copyWith(name: _name.text, phone: _phone.text),
            );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(copy.saved)));
          },
        ),
      ],
    );
  }

  InputDecoration _field(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: AppColors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.gold, width: 2.5),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.gold, width: 2.5),
    ),
  );
}

class _AdsSection extends StatelessWidget {
  const _AdsSection();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final settings = AppScope.of(context).settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.adLanguage, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in adDialects)
                ChoiceTag(
                  label: dialectLabel(id, english: copy.english),
                  selected: settings.adDialect == id,
                  onTap: () => settings.setAdDialect(id),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(copy.pick('العملة', 'Currency'), style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in adCurrencies)
                ChoiceTag(
                  label: id,
                  selected: settings.adCurrency == id,
                  onTap: () => settings.setAdCurrency(id),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(copy.toneLabel, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in toneIds)
                ChoiceTag(
                  label: toneLabel(id),
                  selected: settings.defaultTone == id,
                  onTap: () => settings.setDefaultTone(id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppSection extends StatelessWidget {
  const _AppSection();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final settings = AppScope.of(context).settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.appLanguage, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceTag(
                label: copy.arabicLanguage,
                selected: !settings.isEnglish,
                onTap: () => settings.setLanguage('ar'),
              ),
              ChoiceTag(
                label: copy.englishLanguage,
                selected: settings.isEnglish,
                onTap: () => settings.setLanguage('en'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(copy.themeLabel, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceTag(
                label: copy.themeLight,
                selected: !settings.dark,
                onTap: () => settings.setDark(false),
              ),
              ChoiceTag(
                label: copy.themeDark,
                selected: settings.dark,
                onTap: () => settings.setDark(true),
              ),
            ],
          ),
          const SizedBox(height: 18),
          OutlineBox(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    copy.notifications,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Switch(
                  value: settings.notifications,
                  onChanged: settings.setNotifications,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpSection extends StatelessWidget {
  const _HelpSection();

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Column(
      children: [
        OutlineBox(
          onTap: () => openLegalUrl('mailto:${Copy.contactEmail}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy.supportTitle,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(copy.supportBody, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 4),
              const Text(
                Copy.contactEmail,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _Entry(
          Icons.privacy_tip_outlined,
          copy.privacyTitle,
          copy.privacyLinkSub,
          () => openLegalUrl('/privacy-policy'),
          rtl: rtl,
        ),
        _Entry(
          Icons.delete_outline_rounded,
          copy.deleteLinkTitle,
          copy.deleteLinkSub,
          () => openLegalUrl('/delete-account'),
          rtl: rtl,
        ),
        _Entry(
          Icons.gavel_outlined,
          copy.termsTitle,
          copy.termsLinkSub,
          () => openLegalUrl('/terms'),
          rtl: rtl,
        ),
      ],
    );
  }
}

class _TextBlock extends StatelessWidget {
  const _TextBlock(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return OutlineBox(
      child: Text(text, style: const TextStyle(height: 1.6, fontWeight: FontWeight.w700)),
    );
  }
}
