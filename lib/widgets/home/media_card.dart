import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../glass_card.dart';
import 'wave_line.dart';

class MediaCard extends StatefulWidget {
  const MediaCard({super.key});
  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  bool playing = true;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: low,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.music_note, color: steel),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Reproduciendo',
                    style: TextStyle(fontSize: 12, color: silver),
                  ),
                  Text(
                    'Steel Horizon',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.blinker(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  const Text(
                    'Kairo & Vesper',
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(
          height: 48,
          width: double.infinity,
          child: WaveLine(playing: playing, progress: 0.54),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(onPressed: () {}, icon: const Icon(Icons.skip_previous)),
            IconButton.filled(
              onPressed: () => setState(() => playing = !playing),
              style: IconButton.styleFrom(
                backgroundColor: silver,
                foregroundColor: surface,
              ),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            ),
            IconButton(onPressed: () {}, icon: const Icon(Icons.skip_next)),
          ],
        ),
      ],
    ),
  );
}
