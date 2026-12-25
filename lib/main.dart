import 'package:flutter/services.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_router.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/core/theme/app_theme.dart';
import 'package:laqta/services/app_services.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.navy,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(LaqtaApp(services: await AppServices.create()));
}

class LaqtaApp extends StatelessWidget {
  const LaqtaApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: MaterialApp(
        title: '${AppStrings.appName} — ${AppStrings.tagline}',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: services.messenger,
        locale: const Locale('ar', 'SA'),
        supportedLocales: const [
          Locale('ar', 'SA'),
          Locale('ar'),
          Locale('en'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        builder: (context, child) => SettingsScope(
          settings: services.settings,
          child: ListenableBuilder(
            listenable: services.settings,
            builder: (context, _) {
              final en = services.settings.isEnglish;
              return Theme(
                data: services.settings.dark ? AppTheme.dark : AppTheme.light,
                child: Directionality(
                  textDirection: en ? TextDirection.ltr : TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          ),
        ),
        // First launch → 3 intro screens → login (or guest) → shop profile.
        initialRoute: !services.settings.onboardingDone
            ? AppRoutes.onboarding
            : services.auth.available && services.auth.needsLogin
            ? AppRoutes.login
            : AppRoutes.shell,
        onGenerateRoute: AppRouter.onGenerateRoute,
      ),
    );
  }
}
