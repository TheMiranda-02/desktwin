import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../net/pc_status.dart';
import '../../theme/app_colors.dart';
import '../glass_card.dart';

class HeaderCard extends StatelessWidget {
  const HeaderCard({super.key, required this.pcName, required this.onMenu});
  final String pcName;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PcStatus.instance,
    builder: (_, _) {
      final s = PcStatus.instance;
      return GlassCard(
        padding: 6,
        radius: 16,
        child: Row(
          children: [
            IconButton(
              onPressed: onMenu,
              icon: const Icon(Icons.menu, size: 20, color: silver),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 4),
            Text(
              'SecondPanel',
              style: GoogleFonts.blinker(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: text,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: silver.withAlpha(50)),
              ),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 8, color: s.online ? ok : muted),
                  const SizedBox(width: 8),
                  Text(
                    pcName,
                    style: GoogleFonts.ubuntuMono(fontSize: 12, color: text),
                  ),
                  if (s.online && s.ms != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${s.ms} ms',
                      style: GoogleFonts.ubuntuMono(fontSize: 12, color: muted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              s.online ? 'Conectada' : 'Sin conexión',
              style: TextStyle(fontSize: 12, color: s.online ? silver : muted),
            ),
            const SizedBox(width: 8),
          ],
        ),
      );
    },
  );
}
