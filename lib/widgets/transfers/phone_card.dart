import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../transfers/transfer_controller.dart';
import '../../utils/format_bytes.dart';
import '../dashed_box.dart';
import '../glass_card.dart';
import '../../net/pc_status.dart';

class PhoneCard extends StatefulWidget {
  const PhoneCard({super.key, required this.pcName});
  final String pcName;
  @override
  State<PhoneCard> createState() => _PhoneCardState();
}

class _PhoneCardState extends State<PhoneCard> {
  final t = TransferController.instance;
  bool review = false;

  Widget errorLine() => t.error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 4),
          child: SizedBox(
            width: 230,
            child: Text(
              t.error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: t.errorIsInfo ? champagne : bad,
              ),
            ),
          ),
        );

  Widget content() {
    const small = TextStyle(fontSize: 12, color: muted);
    final mono = GoogleFonts.ubuntuMono(fontSize: 12, color: silver);
    final total = t.selected.fold<int>(0, (sum, f) => sum + f.size);
    final n = t.selected.length;
    final count = '$n ${n == 1 ? 'archivo' : 'archivos'}';

    if (review && t.phase == Phase.ready) {
      return Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: n,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.selected[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: text),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatBytes(t.selected[i].size),
                      style: GoogleFonts.ubuntuMono(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => review = false),
            child: const Text('Listo'),
          ),
        ],
      );
    }

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: switch (t.phase) {
          Phase.idle => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.upload_file, size: 28, color: champagne),
              const SizedBox(height: 4),
              const Text(
                'Selecciona tus archivos',
                style: TextStyle(fontSize: 14, color: text),
              ),
              const Text('Explora los archivos de tu celular', style: small),
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: t.pick,
                child: const Text('Seleccionar archivos'),
              ),
              errorLine(),
            ],
          ),
          Phase.preparing => const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2, color: silver),
              ),
              SizedBox(height: 8),
              Text(
                'Preparando archivos…',
                style: TextStyle(fontSize: 14, color: text),
              ),
              Text('Comprobando la conexión con la PC', style: small),
            ],
          ),
          Phase.ready => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle_outline, size: 28, color: ok),
              const SizedBox(height: 4),
              const Text(
                '¡Archivos listos!',
                style: TextStyle(fontSize: 14, color: text),
              ),
              Text('$count · ${formatBytes(total)}', style: mono),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => setState(() => review = true),
                    child: const Text('Revisar'),
                  ),
                  TextButton(
                    onPressed: () {
                      review = false;
                      t.clear();
                    },
                    style: TextButton.styleFrom(foregroundColor: bad),
                    child: const Text('Quitar'),
                  ),
                ],
              ),
              errorLine(),
            ],
          ),
          Phase.sending => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2, color: silver),
              ),
              const SizedBox(height: 8),
              const Text(
                'Enviando archivos…',
                style: TextStyle(fontSize: 14, color: text),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: 190,
                child: LinearProgressIndicator(
                  value: t.progress,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(999),
                  backgroundColor: surface,
                  color: steel,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${(t.progress * 100).round()}% · ${formatBytes(t.speed.round())}/s · '
                'archivo ${t.fileIndex} de ${t.fileCount}',
                style: mono,
              ),
            ],
          ),
          Phase.completed => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.task_alt, size: 28, color: ok),
              const SizedBox(height: 4),
              const Text(
                '¡Transferencia completada!',
                style: TextStyle(fontSize: 14, color: text),
              ),
              Text('Archivos entregados a ${widget.pcName}', style: small),
            ],
          ),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.ubuntuMono(fontSize: 12, color: muted);
    return ListenableBuilder(
      listenable: t,
      builder: (_, _) => GlassCard(
        padding: 12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mi celular',
                        style: GoogleFonts.blinker(
                          fontSize: 20,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          color: text,
                        ),
                      ),
                      Text(
                        '→ ${widget.pcName} · Descargas\\SecondPanel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mono,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ListenableBuilder(
                  listenable: PcStatus.instance,
                  builder: (_, _) {
                    final up = PcStatus.instance.online;
                    final color = up ? ok : champagne;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withAlpha(35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        up ? 'PC en línea' : 'PC sin conexión',
                        style: TextStyle(fontSize: 12, color: color),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(child: DashedBox(child: content())),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: t.phase == Phase.ready ? t.send : null,
              icon: const Icon(Icons.send, size: 18),
              label: const Text('Enviar a PC'),
            ),
          ],
        ),
      ),
    );
  }
}
