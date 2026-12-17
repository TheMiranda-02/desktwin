import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import 'home_screen.dart';

class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key});
  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  final ip = TextEditingController();
  final code = TextEditingController();
  bool busy = false, connected = false, scanning = false;
  String? error, pcName, token;
  int port = 8765;

  @override
  void initState() {
    super.initState();
    restore();
  }

  @override
  void dispose() {
    ip.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    ip.text = p.getString('ip') ?? '';
    port = p.getInt('port') ?? 8765;
    token = p.getString('token');
    setState(() => pcName = p.getString('pc'));
    if (token != null) reconnect();
  }

  Future<Map<String, dynamic>> request(String path, {Map? body}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final uri = Uri(
        scheme: 'http',
        host: ip.text.trim(),
        port: port,
        path: path,
      );
      final req = await client.openUrl(body == null ? 'GET' : 'POST', uri);
      if (token != null) req.headers.set('Authorization', 'Bearer $token');
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.contentType = ContentType.json;
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(const Duration(seconds: 5));
      final data = await utf8.decoder.bind(res).join();
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
      return jsonDecode(data) as Map<String, dynamic>;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
      connected = true;
    } on HttpException catch (e) {
      connected = false;
      error = e.message == '429'
          ? 'Demasiados intentos. Reinicia el agente en la PC.'
          : 'Código o vinculación no válidos. Vuelve a vincular.';
    } catch (_) {
      connected = false;
      error = 'No encuentro la PC. Revisa la IP, el Wi-Fi y el agente.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (connected) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => HomeScreen(pcName: pcName!)),
      );
    }
  }

  Future<void> pair() => run(() async {
    token = null;
    final r = await request('/pair', body: {'code': code.text.trim()});
    token = r['token'] as String;
    pcName = r['name'] as String;
    final p = await SharedPreferences.getInstance();
    await p.setString('ip', ip.text.trim());
    await p.setInt('port', port);
    await p.setString('token', token!);
    await p.setString('pc', pcName!);
  });

  Future<void> reconnect() => run(() async {
    pcName = (await request('/ping'))['name'] as String;
  });

  Future<void> forget() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    if (!mounted) return;
    setState(() {
      token = pcName = error = null;
      connected = false;
      code.clear();
    });
  }

  void onScan(BarcodeCapture capture) {
    if (!scanning || capture.barcodes.isEmpty) return;
    final uri = Uri.tryParse(capture.barcodes.first.rawValue ?? '');
    if (uri == null || uri.scheme != 'secondpanel') return;
    ip.text = uri.queryParameters['ip'] ?? '';
    port = int.tryParse(uri.queryParameters['port'] ?? '') ?? 8765;
    code.text = uri.queryParameters['code'] ?? '';
    setState(() => scanning = false);
    pair();
  }

  Widget title(String s) => Text(
    s,
    style: GoogleFonts.blinker(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: text,
    ),
  );

  Widget field(TextEditingController c, String label) => TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    style: GoogleFonts.ubuntuMono(color: text),
    decoration: InputDecoration(
      labelText: label,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Widget statusPanel() {
    if (scanning) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: MobileScanner(onDetect: onScan),
      );
    }
    final color = connected ? ok : (error != null ? bad : steel);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const CircularProgressIndicator()
        else
          Icon(
            connected ? Icons.check_circle_outline : Icons.computer,
            size: 56,
            color: color,
          ),
        const SizedBox(height: 12),
        title(
          busy
              ? 'Conectando…'
              : connected
              ? 'Conectado'
              : 'Sin conexión',
        ),
        const SizedBox(height: 4),
        Text(
          error ??
              (connected
                  ? '$pcName · ${ip.text}'
                  : 'Usa el mismo Wi-Fi en ambos equipos'),
          textAlign: TextAlign.center,
          style: TextStyle(color: error != null ? bad : muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget formPanel() {
    final saved = token != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(saved ? 'Tu PC vinculada' : 'Vincular tu PC'),
        const Spacer(),
        if (!saved) ...[
          field(ip, 'Dirección IP'),
          const SizedBox(height: 10),
          field(code, 'Código de 6 dígitos'),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: busy ? null : pair,
            child: const Text('Vincular'),
          ),
          TextButton.icon(
            onPressed: busy ? null : () => setState(() => scanning = !scanning),
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(scanning ? 'Cerrar cámara' : 'Escanear QR'),
          ),
        ] else ...[
          FilledButton(
            onPressed: busy ? null : reconnect,
            child: const Text('Reconectar'),
          ),
          TextButton(
            onPressed: busy ? null : forget,
            child: const Text('Olvidar PC'),
          ),
        ],
        const Spacer(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              height: (box.maxHeight - 32).clamp(300.0, 480.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: GlassCard(child: statusPanel())),
                  const SizedBox(width: 12),
                  Expanded(child: GlassCard(child: formPanel())),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
