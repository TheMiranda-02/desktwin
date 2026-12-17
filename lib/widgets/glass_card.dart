import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = 16,
    this.radius = 20,
  });
  final Widget child;
  final double padding, radius;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: card.withAlpha(150),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: silver.withAlpha(50)),
    ),
    child: child,
  );
}
