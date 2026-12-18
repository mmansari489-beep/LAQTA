import 'package:laqta/core/l10n/copy.dart';
import 'package:laqta/core/router/app_routes.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/features/home/recent_post_card.dart';
import 'package:laqta/services/app_services.dart';
import 'package:laqta/shared/widgets/chunky_button.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:material_ui/material_ui.dart';

/// Every saved ad, using the same tall cards as Home.
class MyAdsPage extends StatelessWidget {
  const MyAdsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = Copy.of(context);
    final history = AppScope.of(context).history;
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                copy.myAdsTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                  color: AppColors.gold,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: history,
            builder: (context, _) {
              final items = history.items;
              if (items.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    OutlineBox(
                      radius: 20,
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.collections_bookmark_outlined,
                            size: 42,
                            color: AppColors.navy,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            copy.myAdsEmptyTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            copy.myAdsEmptyBody,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ChunkyButton(
                            label: copy.myAdsAction,
                            height: 48,
                            onPressed: () => Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.snap),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  for (final e in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: RecentPostCard(entry: e),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
