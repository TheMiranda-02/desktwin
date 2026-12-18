import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../net/pc_link.dart';
import '../theme/app_colors.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import 'home_screen.dart';

class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key, this.autoEnter = true});

  /// Si ya hay una PC vinculada, entra al inicio sin esperar a que responda.
  final bool autoEnter;

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  bool busy = false, connected = false, scanning = false;
  String? error;
  PcLink? link;

  @override
  void initState() {
    super.initState();
    restore();
  }

  void goHome() => Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => HomeScreen(pcName: link?.name ?? 'PC')),
  );

  Future<void> restore() async {
    link = await PcLink.saved();
    if (!mounted) return;
    if (link != null && widget.autoEnter) {
      goHome();
      return;
    }
    setState(() {});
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
    } on HandshakeException {
      connected = false;
      error = 'Esta PC no coincide con la que vinculaste. Vuelve a vincular.';
    } on HttpException catch (e) {
      connected = false;
      error = e.message == '429'
          ? 'Demasiados intentos. Reinicia el agente en la PC.'
          : 'Código o vinculación no válidos. Vuelve a vincular.';
    } catch (_) {
      connected = false;
      error =
          'No encuentro la PC. Revisa el Wi-Fi y que el agente esté encendido.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (connected) goHome();
  }

  Future<void> pairWith(PcLink target, String code) => run(() async {
    final r = await target.request('POST', '/pair', body: {'code': code});
    target.token = r['token'] as String;
    target.name = r['name'] as String;
    await target.save();
    link = target;
  });

  Future<void> reconnect() => run(() async {
    final r = await link!.request('GET', '/ping');
    link!.name = r['name'] as String;
  });

  Future<void> forget() async {
    await PcLink.forget();
    if (!mounted) return;
    setState(() {
      link = null;
      error = null;
      connected = false;
    });
  }

  void onScan(BarcodeCapture capture) {
    if (!scanning || capture.barcodes.isEmpty) return;
    final uri = Uri.tryParse(capture.barcodes.first.rawValue ?? '');
    if (uri == null || uri.scheme != 'secondpanel') return;
    final q = uri.queryParameters;
    final host = q['ip'], fp = q['fp']?.toLowerCase(), code = q['code'];
    if (host == null || code == null || fp == null || fp.length != 64) return;
    setState(() => scanning = false);
    pairWith(
      PcLink(
        host: host,
        port: int.tryParse(q['port'] ?? '') ?? 8765,
        fingerprint: fp,
      ),
      code,
    );
  }

  Widget title(String s) => Text(
    s,
    style: GoogleFonts.blinker(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: text,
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
              (link != null
                  ? '${link?.name} · ${link?.host}'
                  : 'Usa el mismo Wi-Fi en ambos equipos'),
          textAlign: TextAlign.center,
          style: TextStyle(color: error != null ? bad : muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget formPanel() {
    final saved = link != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(saved ? 'Tu PC vinculada' : 'Vincular tu PC'),
        const Spacer(),
        if (!saved) ...[
          const Text(
            'Ejecuta el agente en tu PC y escanea el QR que aparece en su ventana.',
            style: TextStyle(fontSize: 13, color: muted),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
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
            onPressed: busy ? null : goHome,
            child: const Text('Ir al inicio'),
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
