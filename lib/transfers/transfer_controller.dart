import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_keys.dart';
import '../net/pc_link.dart';

enum Phase { idle, preparing, ready, sending, completed }

enum _Reach { online, offline, mismatch }

class QueuedFile {
  QueuedFile({required this.name, required this.size, this.path, this.source});
  final String name;
  int size;
  final String? path;
  final PlatformFile? source;

  Map<String, dynamic> toJson() => {'name': name, 'size': size, 'path': path};

  static QueuedFile fromJson(Map<String, dynamic> j) =>
      QueuedFile(name: j['name'], size: j['size'], path: j['path']);

  Future<bool> exists() async =>
      source != null || (path != null && await File(path!).exists());

  Stream<List<int>> open() =>
      source != null ? source!.readAsByteStream() : File(path!).openRead();
}

class DoneItem {
  DoneItem(this.name, this.size, this.time);
  final String name;
  final int size;
  final DateTime time;
}

class TransferController extends ChangeNotifier {
  static final instance = TransferController();
  static const mismatchText =
      'Esta PC no coincide con la vinculada. Vincula de nuevo.';

  Phase phase = Phase.idle;
  List<QueuedFile> selected = [];
  final List<QueuedFile> pending = [];
  final List<DoneItem> completed = [];
  QueuedFile? current;
  String? error, currentName;
  bool errorIsInfo = false;
  bool pcOnline = false;
  int currentSize = 0, currentSent = 0, doneBytes = 0, totalBytes = 0;
  int fileIndex = 0, fileCount = 0;
  double speed = 0; // bytes por segundo

  HttpClient? _client;
  bool _cancelled = false, _checking = false, _prompted = false;
  Timer? _resetTimer, _watcher;

  double get progress => totalBytes <= 0
      ? 0
      : ((doneBytes + currentSent) / totalBytes).clamp(0.0, 1.0).toDouble();
  double get currentProgress => currentSize <= 0
      ? 0
      : (currentSent / currentSize).clamp(0.0, 1.0).toDouble();

  // ---------- Guardado en el celular ----------

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final savedPending = p.getString('pending');
      final savedDone = p.getString('completed');
      if (savedPending != null) {
        for (final j in jsonDecode(savedPending) as List) {
          pending.add(QueuedFile.fromJson(j as Map<String, dynamic>));
        }
      }
      if (savedDone != null) {
        for (final j in jsonDecode(savedDone) as List) {
          completed.add(
            DoneItem(
              j['name'],
              j['size'],
              DateTime.fromMillisecondsSinceEpoch(j['ms']),
            ),
          );
        }
      }
    } catch (_) {}
    _watcher ??= Timer.periodic(const Duration(seconds: 10), (_) => _check());
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'pending',
      jsonEncode([
        for (final f in pending)
          if (f.path != null) f.toJson(),
      ]),
    );
    await p.setString(
      'completed',
      jsonEncode([
        for (final d in completed)
          {'name': d.name, 'size': d.size, 'ms': d.time.millisecondsSinceEpoch},
      ]),
    );
  }

  // ---------- Selección ----------

  void _finish() {
    phase = selected.isEmpty ? Phase.idle : Phase.ready;
    notifyListeners();
  }

  void _say(String text, {required bool info}) {
    error = text;
    errorIsInfo = info;
    notifyListeners();
  }

  Future<void> pick() async {
    _resetTimer?.cancel();
    error = null;
    phase = Phase.preparing;
    notifyListeners();
    var picked = <QueuedFile>[];
    try {
      final result = await FilePicker.pickFiles();
      picked = [
        for (final f in result)
          QueuedFile(
            name: f.name,
            size: await f.length(),
            path: f.path,
            source: f,
          ),
      ];
    } catch (_) {
      _say('No se pudo abrir el selector de archivos', info: false);
    }
    if (picked.isNotEmpty) selected = picked;
    _finish();
  }

  void clear() {
    selected = [];
    error = null;
    _finish();
  }

  void removePending(QueuedFile file) {
    pending.remove(file);
    _save();
    notifyListeners();
  }

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  // ---------- Envío ----------

  Future<void> send() async {
    if (phase != Phase.ready || selected.isEmpty) return;
    await _transfer(fromPending: false);
  }

  Future<void> sendPending() async {
    if ((phase != Phase.idle && phase != Phase.ready) || pending.isEmpty) {
      return;
    }
    await _transfer(fromPending: true);
  }

  void _queueSelected() {
    pending.addAll(selected);
    selected = [];
    pcOnline = false;
    _prompted = false;
  }

  Future<_Reach> _reach(PcLink link) async {
    try {
      await link.request('GET', '/ping');
      return _Reach.online;
    } on HandshakeException {
      return _Reach.mismatch;
    } catch (_) {
      return _Reach.offline;
    }
  }

  Future<void> _transfer({required bool fromPending}) async {
    final link = await PcLink.saved();
    if (link == null) {
      _say('Vincula tu PC primero', info: false);
      return;
    }
    final list = fromPending ? pending : selected;
    if (list.isEmpty) return;
    _resetTimer?.cancel();
    final queue = [...list];
    error = null;
    phase = Phase.preparing;
    notifyListeners();

    final reach = await _reach(link);
    if (reach == _Reach.mismatch) {
      _say(mismatchText, info: false);
      _finish();
      return;
    }
    if (reach == _Reach.offline) {
      if (!fromPending) _queueSelected();
      await _save();
      _say(
        'La PC no está disponible. Tus archivos están en Pendientes.',
        info: true,
      );
      _finish();
      return;
    }

    _cancelled = false;
    pcOnline = true;
    totalBytes = queue.fold(0, (sum, f) => sum + f.size);
    fileCount = queue.length;
    doneBytes = 0;
    speed = 0;
    var sent = 0;
    final skipped = <String>[];
    phase = Phase.sending;
    notifyListeners();

    for (var i = 0; i < queue.length; i++) {
      final item = queue[i];
      fileIndex = i + 1;
      current = item;
      currentName = item.name;
      currentSent = 0;
      if (!await item.exists()) {
        skipped.add(item.name);
        totalBytes -= item.size;
        list.remove(item);
        continue;
      }
      if (item.source == null) {
        final real = await File(item.path!).length();
        totalBytes += real - item.size;
        item.size = real;
      }
      currentSize = item.size;
      notifyListeners();
      try {
        await _upload(item, link);
        list.remove(item);
        doneBytes += item.size;
        sent++;
        completed.insert(0, DoneItem(item.name, item.size, DateTime.now()));
        if (completed.length > 30) completed.removeLast();
        await _save();
      } catch (e) {
        current = null;
        currentName = null;
        if (_cancelled) {
          error = 'Envío cancelado';
          errorIsInfo = false;
        } else if (e is HandshakeException) {
          error = mismatchText;
          errorIsInfo = false;
        } else {
          if (!fromPending) _queueSelected();
          pcOnline = false;
          _prompted = false;
          error = 'Se perdió la conexión con la PC. Lo que faltó quedó en Pendientes.';
          errorIsInfo = true;
        }
        await _save();
        _finish();
        return;
      }
    }

    current = null;
    currentName = null;
    if (skipped.isNotEmpty) {
      error = skipped.length == 1
          ? '${skipped.first} ya no estaba disponible y se quitó.'
          : '${skipped.length} archivos ya no estaban disponibles y se quitaron.';
      errorIsInfo = true;
    }
    await _save();
    if (sent > 0) {
      phase = Phase.completed;
      notifyListeners();
      _resetTimer = Timer(const Duration(milliseconds: 2600), _finish);
    } else {
      _finish();
    }
  }

  Future<void> _upload(QueuedFile item, PcLink link) async {
    final client = link.newClient();
    _client = client;
    try {
      final req = await client.postUrl(
        link.uri('/upload', {'name': item.name}),
      );
      req.headers.set('Authorization', 'Bearer ${link.token}');
      req.headers.contentType = ContentType.binary;
      req.contentLength = item.size;

      final clock = Stopwatch()..start();
      var lastNotify = 0, lastTick = 0, lastBytes = 0;
      await req.addStream(
        item.open().map((chunk) {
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

  // ---------- Vigilar si la PC volvió ----------

  Future<void> _check() async {
    if (pending.isEmpty ||
        phase == Phase.sending ||
        phase == Phase.preparing ||
        _checking) {
      return;
    }
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    _checking = true;
    try {
      final link = await PcLink.saved();
      if (link == null) return;
      final online = (await _reach(link)) == _Reach.online;
      if (online != pcOnline) {
        pcOnline = online;
        notifyListeners();
      }
      if (!online) {
        _prompted = false;
      } else if (!_prompted) {
        _prompted = true;
        _announce();
      }
    } finally {
      _checking = false;
    }
  }

  void _announce() {
    final n = pending.length;
    messengerKey.currentState
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Tu PC está disponible · $n ${n == 1 ? 'archivo pendiente' : 'archivos pendientes'}',
          ),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(label: 'Enviar', onPressed: sendPending),
        ),
      );
  }
}
