import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../net/pc_link.dart';
import '../../theme/app_colors.dart';
import '../glass_card.dart';
import 'wave_line.dart';

class MediaCard extends StatefulWidget {
  const MediaCard({super.key});
  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  Map<String, dynamic> data = {};
  Timer? syncTimer;
  Timer? tickTimer;
  double basePosition = 0;
  DateTime? syncedAt;
  bool loading = false;
  int requestSeq = 0;

  @override
  void initState() {
    super.initState();
    load();
    syncTimer = Timer.periodic(const Duration(seconds: 2), (_) => load());
    tickTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted && data['playing'] == true) setState(() {});
    });
  }

  @override
  void dispose() {
    syncTimer?.cancel();
    tickTimer?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> call(String method, String path) async {
    final link = await PcLink.saved();
    if (link == null) throw const HttpException('sin vinculación');
    return link.request(method, path);
  }

  double get currentPosition {
    final num duration = data['duration'] ?? 0;
    if (data['playing'] != true || syncedAt == null) return basePosition;
    final elapsed =
        DateTime.now().difference(syncedAt!).inMilliseconds / 1000.0;
    final next = basePosition + elapsed;
    return duration > 0 ? next.clamp(0.0, duration.toDouble()) : next;
  }

  Future<void> load({bool force = false}) async {
    final state = WidgetsBinding.instance.lifecycleState;
    if ((!force && loading) ||
        (state != null && state != AppLifecycleState.resumed)) {
      return;
    }
    loading = true;
    final seq = ++requestSeq;
    try {
      final started = DateTime.now();
      final result = await call('GET', '/media');
      final halfRtt = DateTime.now().difference(started) ~/ 2;
      if (!mounted || seq != requestSeq) return;

      final sameTrack =
          result['title'] == data['title'] &&
          result['artist'] == data['artist'] &&
          result['playing'] == data['playing'];
      final serverPos = (result['position'] as num?)?.toDouble() ?? 0;
      final drift = (serverPos - currentPosition).abs();

      setState(() {
        data = result;
        if (!sameTrack || result['playing'] != true || drift >= 0.6) {
          basePosition = serverPos;
          syncedAt = DateTime.now().subtract(halfRtt);
        }
      });
    } catch (_) {
      // Mantiene el estado actual ante un microcorte de red.
    } finally {
      if (seq == requestSeq) loading = false;
    }
  }

  Future<void> send(String action) async {
    try {
      await call('POST', '/media/$action');
      await Future.delayed(const Duration(milliseconds: 250));
      await load(force: true);
    } catch (_) {}
  }

  String time(num s) =>
      '${s ~/ 60}:${(s.toInt() % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final playing = data['playing'] == true;
    final String title = data['title'] ?? 'Nada reproduciéndose';
    final String artist = data['artist'] ?? '';
    final double position = currentPosition;
    final num duration = data['duration'] ?? 0;

    return GlassCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.music_note, size: 32, color: steel),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.blinker(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: text,
                      ),
                    ),
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: WaveLine(
              playing: playing,
              progress: duration > 0 ? (position / duration).toDouble() : 0,
            ),
          ),
          Text(
            '${time(position)} / ${time(duration)}',
            style: GoogleFonts.ubuntuMono(fontSize: 12, color: muted),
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
}
