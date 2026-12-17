import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  Future<void> send(String action) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final p = await SharedPreferences.getInstance();
      final uri = Uri(
        scheme: 'http',
        host: p.getString('ip'),
        port: p.getInt('port') ?? 8765,
        path: '/media/$action',
      );
      final req = await client.postUrl(uri);
      req.headers.set('Authorization', 'Bearer ${p.getString('token')}');
      final res = await req.close().timeout(const Duration(seconds: 3));
      await res.drain();
      if (res.statusCode != 200) throw const HttpException('rechazado');
      if (action == 'play' && mounted) setState(() => playing = !playing);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo enviar a la PC')),
        );
      }
    } finally {
      client.close(force: true);
    }
  }

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Row(
          children: [
            Icon(Icons.music_note, size: 32, color: steel),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Multimedia de tu PC',
                style: TextStyle(fontSize: 16, color: text),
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
            IconButton(
              onPressed: () => send('prev'),
              icon: const Icon(Icons.skip_previous),
            ),
            IconButton.filled(
              onPressed: () => send('play'),
              style: IconButton.styleFrom(
                backgroundColor: silver,
                foregroundColor: surface,
              ),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            ),
            IconButton(
              onPressed: () => send('next'),
              icon: const Icon(Icons.skip_next),
            ),
          ],
        ),
      ],
    ),
  );
}
