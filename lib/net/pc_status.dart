import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'pc_link.dart';

class PcStatus extends ChangeNotifier {
  static final instance = PcStatus();

  bool online = false;
  int? ms;
  Timer? _timer;
  bool _busy = false;

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 8), (_) => check());
    check();
  }

  Future<void> check() async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (_busy || (state != null && state != AppLifecycleState.resumed)) return;
    _busy = true;
    var up = false;
    int? latency;
    try {
      final link = await PcLink.saved();
      if (link != null) {
        final clock = Stopwatch()..start();
        await link.request('GET', '/ping');
        latency = clock.elapsedMilliseconds;
        up = true;
      }
    } catch (_) {}
    _busy = false;
    if (up != online || latency != ms) {
      online = up;
      ms = latency;
      notifyListeners();
    }
  }
}
