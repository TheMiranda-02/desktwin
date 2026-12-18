import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../net/pc_link.dart';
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
    try {
      final link = await PcLink.saved();
      if (link != null) result = await link.request('GET', '/stats');
    } catch (_) {
      // Sin conexión: las cards muestran guiones.
    }
    busy = false;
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
