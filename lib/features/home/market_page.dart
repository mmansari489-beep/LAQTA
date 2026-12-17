import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/theme/app_colors.dart';
import 'package:laqta/shared/widgets/outline_box.dart';
import 'package:material_ui/material_ui.dart';

class MarketPage extends StatelessWidget {
  const MarketPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.navy,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 48),
            child: const Center(child: _SoonCard()),
          ),
        ),
      ),
    );
  }
}

class _SoonCard extends StatelessWidget {
  const _SoonCard();

  @override
  Widget build(BuildContext context) {
    return const OutlineBox(
      radius: 24,
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.storefront_outlined, size: 52),
          SizedBox(height: 12),
          Text(
            AppStrings.marketSoonTitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
          ),
          SizedBox(height: 8),
          Text(
            AppStrings.marketSoonBody,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, height: 1.55),
          ),
        ],
      ),
    );
  }
}
