import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/shell/app_shell.dart';
import 'package:laqta/features/auth/login_page.dart';
import 'package:laqta/features/onboarding/onboarding_page.dart';
import 'package:laqta/features/plans/plans_page.dart';
import 'package:laqta/features/profile/profile_page.dart';
import 'package:laqta/features/snap_post/ready_post_page.dart';
import 'package:laqta/features/snap_post/reel_page.dart';
import 'package:laqta/features/snap_post/snap_page.dart';
import 'package:laqta/features/settings/settings_page.dart';
import 'package:laqta/features/video_captions/video_editor_page.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    Widget page;
    switch (settings.name) {
      case AppRoutes.onboarding:
        page = const OnboardingPage();
      case AppRoutes.login:
        page = const LoginPage();
      case AppRoutes.signIn:
        page = const LoginPage(fromAccount: true);
      case AppRoutes.profileSetup:
        page = const ProfilePage(setup: true);
      case AppRoutes.profile:
        page = const ProfilePage();
      case AppRoutes.snap:
        page = const SnapPage();
      case AppRoutes.post:
        final args = settings.arguments;
        page = args is ReadyPostArgs
            ? ReadyPostPage(args: args)
            : const AppShell();
      case AppRoutes.editor:
        final video = settings.arguments;
        page = VideoEditorPage(
          args: video is VideoEditorArgs ? video : const VideoEditorArgs(),
        );
      case AppRoutes.reel:
        final reel = settings.arguments;
        page = reel is ReelArgs ? ReelPage(args: reel) : const AppShell();
      case AppRoutes.settings:
        final section = settings.arguments;
        page = SettingsPage(
          section: section is SettingsSection ? section : null,
        );
      case AppRoutes.plans:
        page = const PlansPage(showBack: true);
      default:
        page = const AppShell();
    }
    return LaqtaRoute<void>(
      settings: settings,
      intoHome: page is AppShell,
      builder: (_) => page,
    );
  }
}

/// Smooth route. Opening the home shell is a short fade so onboarding
/// dissolves into the page instead of cutting. Other routes keep a small slide.
class LaqtaRoute<T> extends PageRouteBuilder<T> {
  LaqtaRoute({
    required super.settings,
    required WidgetBuilder builder,
    bool intoHome = false,
  }) : super(
         transitionDuration: Duration(milliseconds: intoHome ? 520 : 280),
         reverseTransitionDuration: const Duration(milliseconds: 220),
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animation, secondary, child) {
           if (MediaQuery.disableAnimationsOf(context)) return child;
           final curved = CurvedAnimation(
             parent: animation,
             curve: Curves.easeOutCubic,
             reverseCurve: Curves.easeInCubic,
           );
           return FadeTransition(
             opacity: curved,
             child: SlideTransition(
               position: Tween<Offset>(
                 begin: intoHome ? const Offset(0, 0.02) : const Offset(-0.04, 0),
                 end: Offset.zero,
               ).animate(curved),
               child: child,
             ),
           );
         },
       );
}
