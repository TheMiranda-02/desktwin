import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Phase { idle, preparing, ready, sending, completed }

typedef Picked = ({PlatformFile file, int size});

class DoneItem {
  DoneItem(this.name, this.size, this.time);
  final String name;
  final int size;
  final DateTime time;
}

class TransferController extends ChangeNotifier {
  static final instance = TransferController();

  Phase phase = Phase.idle;
  List<Picked> selected = [];
  final List<DoneItem> completed = [];
  String? error, currentName;
  int currentSize = 0, currentSent = 0, doneBytes = 0, totalBytes = 0;
  int fileIndex = 0, fileCount = 0;
  double speed = 0; // bytes por segundo

  HttpClient? _client;
  bool _cancelled = false;
  Timer? _resetTimer;

  double get progress =>
      totalBytes == 0 ? 0 : (doneBytes + currentSent) / totalBytes;
  double get currentProgress =>
      currentSize == 0 ? 0 : currentSent / currentSize;

  Future<void> pick() async {
    _resetTimer?.cancel();
    error = null;
    phase = Phase.preparing;
    notifyListeners();
    var picked = <Picked>[];
    try {
      final result = await FilePicker.pickFiles();
      picked = [for (final f in result) (file: f, size: await f.length())];
    } catch (_) {
      error = 'No se pudo abrir el selector de archivos';
    }
    if (picked.isNotEmpty) selected = picked;
    phase = selected.isEmpty ? Phase.idle : Phase.ready;
    notifyListeners();
  }

  void clear() {
    selected = [];
    error = null;
    phase = Phase.idle;
    notifyListeners();
  }

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  Future<void> send() async {
    if (phase != Phase.ready || selected.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString('ip');
    final token = prefs.getString('token');
    final port = prefs.getInt('port') ?? 8765;
    if (host == null || token == null) {
      error = 'Vincula tu PC primero';
      notifyListeners();
      return;
    }

    final queue = [...selected];
    error = null;
    _cancelled = false;
    totalBytes = queue.fold(0, (sum, f) => sum + f.size);
    fileCount = queue.length;
    doneBytes = 0;
    speed = 0;
    phase = Phase.sending;
    notifyListeners();

    for (var i = 0; i < queue.length; i++) {
      final item = queue[i];
      fileIndex = i + 1;
      currentName = item.file.name;
      currentSize = item.size;
      currentSent = 0;
      notifyListeners();
      try {
        await _upload(item, host, port, token);
        doneBytes += item.size;
        completed.insert(
          0,
          DoneItem(item.file.name, item.size, DateTime.now()),
        );
        if (completed.length > 30) completed.removeLast();
      } catch (_) {
        error = _cancelled
            ? 'Envío cancelado'
            : 'No se pudo enviar ${item.file.name}. Revisa que la PC esté encendida.';
        selected = queue.sublist(i); // lo que falta se queda para reintentar
        currentName = null;
        phase = Phase.ready;
        notifyListeners();
        return;
      }
    }

    currentName = null;
    selected = [];
    phase = Phase.completed;
    notifyListeners();
    _resetTimer = Timer(const Duration(milliseconds: 2600), () {
      phase = Phase.idle;
      notifyListeners();
    });
  }

  Future<void> _upload(Picked item, String host, int port, String token) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    _client = client;
    try {
      final req = await client.postUrl(
        Uri(
          scheme: 'http',
          host: host,
          port: port,
          path: '/upload',
          queryParameters: {'name': item.file.name},
        ),
      );
      req.headers.set('Authorization', 'Bearer $token');
      req.headers.contentType = ContentType.binary;
      req.contentLength = item.size;

      final clock = Stopwatch()..start();
      var lastNotify = 0, lastTick = 0, lastBytes = 0;
      await req.addStream(
        item.file.readAsByteStream().map((chunk) {
          currentSent += chunk.length;
          final ms = clock.elapsedMilliseconds;
          if (ms - lastNotify >= 150) {
            if (ms - lastTick >= 500) {
              speed = (currentSent - lastBytes) * 1000 / (ms - lastTick);
              lastTick = ms;
              lastBytes = currentSent;
            }
            lastNotify = ms;
            notifyListeners();
          }
          return chunk;
        }),
      );
      final res = await req.close().timeout(const Duration(seconds: 30));
      await res.drain<void>();
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
    } finally {
      client.close(force: true);
      _client = null;
    }
  }
}
