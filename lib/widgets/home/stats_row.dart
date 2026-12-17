import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stat_card.dart';

class StatsRow extends StatefulWidget {
  const StatsRow({super.key});
  @override
  State<StatsRow> createState() => _StatsRowState();
}

class _StatsRowState extends State<StatsRow> {
  Map<String, dynamic>? data;
  Timer? timer;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 5), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (busy || (state != null && state != AppLifecycleState.resumed)) return;
    busy = true;
    Map<String, dynamic>? result;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final p = await SharedPreferences.getInstance();
      final uri = Uri(
        scheme: 'http',
        host: p.getString('ip'),
        port: p.getInt('port') ?? 8765,
        path: '/stats',
      );
      final req = await client.getUrl(uri);
      req.headers.set('Authorization', 'Bearer ${p.getString('token')}');
      final res = await req.close().timeout(const Duration(seconds: 3));
      final body = await utf8.decoder.bind(res).join();
      if (res.statusCode == 200) result = jsonDecode(body);
    } catch (_) {
      // Sin conexión: las cards muestran guiones.
    } finally {
      client.close(force: true);
      busy = false;
    }
    if (mounted) setState(() => data = result);
  }

  Widget stat(IconData icon, String title, String key) {
    final num? used = data?['${key}_used'];
    final num? total = data?['${key}_total'];
    final ready = used != null && total != null && total > 0;
    return Expanded(
      child: StatCard(
        icon: icon,
        title: title,
        value: ready ? used / total : 0,
        used: ready
            ? '${used.toStringAsFixed(1)} / ${total.round()} GB'
            : '-- GB',
        free: ready ? '${(total - used).round()} libres' : 'sin datos',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      stat(Icons.memory, 'RAM', 'ram'),
      const SizedBox(width: 12),
      stat(Icons.storage, 'Disco', 'disk'),
    ],
  );
}
