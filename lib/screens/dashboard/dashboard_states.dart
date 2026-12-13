import 'package:material_ui/material_ui.dart';

/// Placeholder rows while the Accueil loads for the first time.
class DashboardSkeletonSliver extends StatelessWidget {
  final EdgeInsets padding;
  const DashboardSkeletonSliver({required this.padding, super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
    final radius = BorderRadius.circular(8);
    return SliverList.separated(
      itemCount: 3,
      separatorBuilder: (context, index) => const SizedBox(height: 24),
      itemBuilder: (context, index) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Padding(
            padding: padding,
            child: Container(
              width: 180,
              height: 20,
              decoration: BoxDecoration(color: color, borderRadius: radius),
            ),
          ),
          SizedBox(
            height: 210,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: padding,
              itemCount: 12,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) => Container(
                width: 140,
                decoration: BoxDecoration(color: color, borderRadius: radius),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centred message with actions, filling the rest of the Accueil.
class DashboardMessageSliver extends StatelessWidget {
  final String text;
  final List<Widget> actions;
  const DashboardMessageSliver({required this.text, this.actions = const [], super.key});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              if (actions.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: actions),
            ],
          ),
        ),
      ),
    );
  }
}
