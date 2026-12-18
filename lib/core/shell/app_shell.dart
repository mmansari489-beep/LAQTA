import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/core/owner_build.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/home/home_page.dart';
import 'package:laqta/features/home/my_ads_page.dart';
import 'package:laqta/features/home/tools_page.dart';
import 'package:laqta/features/account/account_page.dart';
import 'package:material_ui/material_ui.dart';

/// Lets Home open another bottom-nav tab (for example «شوف الكل»).
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.openTab, required super.child});

  final ValueChanged<int> openTab;

  static ShellScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>()!;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => openTab != oldWidget.openTab;
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = AppScope.of(context).auth;
      if (!auth.available && auth.needsLogin) {
        auth.continueAsGuest();
      }
    });
  }

  static const _pages = <Widget>[
    HomePage(),
    MyAdsPage(),
    ToolsPage(),
    AccountPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    return ShellScope(
      openTab: (i) => setState(() => _index = i),
      child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          if (OwnerBuild.enabled) const _OwnerBanner(),
          Expanded(child: IndexedStack(index: _index, children: _pages)),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.navy,
          border: Border(
            top: BorderSide(
              color: AppColors.gold,
              width: AppColors.outlineWidth,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          // Fixed-height bar: big system fonts grow only a little here.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: SizedBox(
              height: 68,
              child: Row(
                children: [
                  _NavItem(
                    Icons.home_outlined,
                    copy.navHome,
                    _index == 0,
                    () => setState(() => _index = 0),
                  ),
                  _NavItem(
                    Icons.collections_bookmark_outlined,
                    copy.navAds,
                    _index == 1,
                    () => setState(() => _index = 1),
                  ),
                  Expanded(
                    child: _CameraButton(
                      onTap: () =>
                          Navigator.of(context).pushNamed(AppRoutes.snap),
                    ),
                  ),
                  _NavItem(
                    Icons.tune_rounded,
                    copy.navTools,
                    _index == 2,
                    () => setState(() => _index = 2),
                  ),
                  _NavItem(
                    Icons.person_outline_rounded,
                    copy.navAccount,
                    _index == 3,
                    () => setState(() => _index = 3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(this.icon, this.label, this.selected, this.onTap);
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: selected ? AppColors.gold : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 22,
                color: selected ? AppColors.navy : AppColors.gold,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 11,
                color: selected ? AppColors.gold : AppColors.mutedOnNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OwnerBanner extends StatelessWidget {
  const _OwnerBanner();

  @override
  Widget build(BuildContext context) {
    final en = Copy.of(context).english;
    return Material(
      color: AppColors.gold,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Text(
            en
                ? 'LAQTA owner test · Premium · 3,500 test points · not the public app'
                : 'نسخة تجربة مالك LAQTA · بريميوم · ٣٥٠٠ نقطة للتجربة · ليست النسخة العامة',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraButton extends StatelessWidget {
  const _CameraButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Transform.translate(
        offset: const Offset(0, -12),
        child: Material(
          color: AppColors.gold,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(
              color: AppColors.gold,
              width: AppColors.outlineWidth,
            ),
          ),
          child: InkWell(
            customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            onTap: onTap,
            child: const SizedBox(
              width: 62,
              height: 62,
              child: Icon(
                Icons.photo_camera_outlined,
                size: 30,
                color: AppColors.navy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
