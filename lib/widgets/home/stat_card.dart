import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../glass_card.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value, // de 0.0 a 1.0
    required this.used,
    required this.free,
  });
  final IconData icon;
  final String title, used, free;
  final double value;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 12, color: muted);
    return GlassCard(
      padding: 12,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: steel),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: text),
                ),
              ),
              Text(
                '${(value * 100).round()}%',
                style: GoogleFonts.blinker(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: silver,
                ),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: value,
            minHeight: 6,
            borderRadius: BorderRadius.circular(999),
            backgroundColor: surface,
            color: steel,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  used,
                  style: small,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(free, style: small),
            ],
          ),
        ],
      ),
    );
  }
}
