import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/l10n/labels.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/services/account_deletion.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/services/auth_service.dart';
import 'package:laqta/services/profile_service.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:laqta/shared/widgets/section_title.dart';
import 'package:laqta/shared/widgets/tag_chip.dart';
import 'package:laqta/shared/widgets/usage_meter.dart';
import 'package:material_ui/material_ui.dart';

/// حسابي: the shop profile («محلي», editable) + the current plan.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.navy,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: services.profile,
                builder: (context, _) {
                  final p = services.profile.profile;
                  return Column(
                    children: [
                      const SizedBox(height: 14),
                      const Text(
                        AppStrings.accountTitle,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 26,
                          color: AppColors.gold,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _Avatar(profile: p),
                      const SizedBox(height: 10),
                      Text(
                        p.hasName ? p.name : AppStrings.yourShop,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          color: AppColors.white,
                        ),
                      ),
                      if (p.city.isNotEmpty || p.activity.isNotEmpty)
                        Text(
                          [
                            p.activity,
                            p.city,
                          ].where((e) => e.isNotEmpty).join(' · '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.mutedOnNavy,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListenableBuilder(
                  listenable: services.auth,
                  builder: (context, _) => _SessionCard(auth: services.auth),
                ),
                const SizedBox(height: 8),
                OutlineBox(
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.settings),
                  child: Row(
                    children: [
                      const Icon(Icons.settings_outlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          Copy.of(context).openSettings,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SectionTitle(AppStrings.myShop),
                ListenableBuilder(
                  listenable: services.profile,
                  builder: (context, _) =>
                      _ShopCard(profile: services.profile.profile),
                ),
                const SizedBox(height: 20),
                const SectionTitle(AppStrings.currentPlanLabel),
                ListenableBuilder(
                  listenable: services.credits,
                  builder: (context, _) {
                    final plan = services.credits.plan;
                    return OutlineBox(
                      radius: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              PriceTagChip(
                                label: planName(plan),
                                dark: true,
                                dot: true,
                              ),
                              PriceTagChip(
                                label: aiLevelLabel(plan),
                                dot: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          UsageMeter(credits: services.credits),
                          const SizedBox(height: 12),
                          ChunkyButton(
                            label: AppStrings.seePlans,
                            variant: ChunkyVariant.navy,
                            height: 48,
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.plans),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                ListenableBuilder(
                  listenable: services.auth,
                  builder: (context, _) =>
                      DeleteAccountButton(signedIn: services.auth.isSignedIn),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.profile});
  final ShopProfile profile;

  @override
  Widget build(BuildContext context) {
    final bytes = profile.logoBytes;
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gold, width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes == null
          ? Icon(
              Icons.storefront_outlined,
              color: AppColors.gold.withValues(alpha: .9),
              size: 40,
            )
          : Image.memory(bytes, fit: BoxFit.cover),
    );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.profile});
  final ShopProfile profile;

  @override
  Widget build(BuildContext context) {
    if (profile.isEmpty) {
      return OutlineBox(
        radius: 20,
        child: Column(
          children: [
            const Icon(Icons.storefront_outlined, size: 34),
            const SizedBox(height: 8),
            const Text(
              AppStrings.profileEmptyTitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            const SizedBox(height: 4),
            const Text(
              AppStrings.profileEmptyBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
            ),
            const SizedBox(height: 12),
            ChunkyButton(
              label: AppStrings.addShop,
              height: 48,
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.profile),
            ),
          ],
        ),
      );
    }
    Widget row(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ],
      ),
    );
    return OutlineBox(
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (profile.name.isNotEmpty)
            row(Icons.storefront_outlined, profile.name),
          if (profile.city.isNotEmpty)
            row(Icons.location_on_outlined, profile.city),
          if (profile.phone.isNotEmpty)
            row(Icons.phone_outlined, profile.phone),
          if (profile.activity.isNotEmpty)
            row(Icons.sell_outlined, profile.activity),
          const SizedBox(height: 4),
          ChunkyButton(
            label: AppStrings.editShop,
            variant: ChunkyVariant.navy,
            height: 48,
            icon: Icons.edit_outlined,
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.profile),
          ),
        ],
      ),
    );
  }
}

/// Who is signed in, or the guest nudge to create an account.
class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.auth});
  final AuthService auth;

  Future<void> _signOut(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await auth.signOut();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.signOutDone)));
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = auth.isSignedIn;
    final label = auth.user?.label ?? '';
    return OutlineBox(
      radius: 20,
      color: signedIn ? AppColors.white : AppColors.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                signedIn
                    ? Icons.verified_user_outlined
                    : Icons.person_outline_rounded,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  signedIn ? AppStrings.signedInAs : AppStrings.guestMode,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (signedIn && label.isNotEmpty)
            Text(
              label,
              textDirection: label.startsWith('+') ? TextDirection.ltr : null,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          if (signedIn)
            Text(
              AppScope.of(context).cloud?.message == null
                  ? (Copy.of(context).english
                        ? 'Synced to cloud'
                        : 'متزامن مع السحابة')
                  : (Copy.of(context).english
                        ? 'Cloud sync is not ready. Your data stays on this device.'
                        : 'تعذّرت المزامنة الآن. بياناتك محفوظة على جهازك.'),
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4),
            ),
          if (!signedIn)
            Text(
              !auth.available
                  ? (Copy.of(context).english
                        ? 'Sign-in is not available. Continue as a guest.'
                        : 'تسجيل الدخول غير متاح. كمّل كضيف.')
                  : AppStrings.guestModeBody,
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5),
            ),
          if (auth.available || signedIn) ...[
            const SizedBox(height: 12),
            ChunkyButton(
              label: signedIn ? AppStrings.signOut : AppStrings.signIn,
              variant: signedIn ? ChunkyVariant.white : ChunkyVariant.navy,
              height: 46,
              onPressed: signedIn
                  ? () => _signOut(context)
                  : () => Navigator.of(context).pushNamed(AppRoutes.signIn),
            ),
          ],
        ],
      ),
    );
  }
}

/// «حذف الحساب» (signed in) / «حذف بياناتي» (guest), with a confirmation.
class DeleteAccountButton extends StatelessWidget {
  const DeleteAccountButton({super.key, required this.signedIn});
  final bool signedIn;

  Future<void> _confirm(BuildContext context) async {
    final services = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: OutlineBox(
          color: AppColors.white,
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.delete_forever_outlined,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      signedIn
                          ? AppStrings.deleteAccount
                          : AppStrings.deleteMyData,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                signedIn
                    ? AppStrings.deleteAccountBody
                    : AppStrings.deleteMyDataBody,
                style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6),
              ),
              if (signedIn) ...[
                const SizedBox(height: 8),
                const Text(
                  AppStrings.deleteSubscriptionNote,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    height: 1.6,
                    color: AppColors.navy,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ChunkyButton(
                label: AppStrings.deleteConfirm,
                variant: ChunkyVariant.navy,
                height: 48,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: AppStrings.deleteCancel,
                variant: ChunkyVariant.white,
                height: 48,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await deleteAccountAndData(services);
    } on Object {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AppStrings.deleteFailed)),
        );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.deleteDone)));
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        key: const Key('delete-account'),
        onPressed: () => _confirm(context),
        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
        label: Text(
          signedIn ? AppStrings.deleteAccount : AppStrings.deleteMyData,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: AppColors.danger,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.danger,
          ),
        ),
      ),
    );
  }
}
