import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../transfers/transfer_controller.dart';
import '../../utils/format_bytes.dart';
import '../glass_card.dart';

class ManagerCard extends StatelessWidget {
  const ManagerCard({super.key});

  @override
  Widget build(BuildContext context) {
    final t = TransferController.instance;
    return ListenableBuilder(
      listenable: t,
      builder: (_, _) {
        final sending = t.phase == Phase.sending && t.currentName != null;
        final waiting = t.pending.where((f) => f != t.current).toList();
        final canSend =
            t.pcOnline && waiting.isNotEmpty && t.phase != Phase.sending;
        return GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Gestor de transferencias',
                style: GoogleFonts.blinker(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: text,
                ),
              ),
              const Text(
                'Cola por Wi-Fi local entre el celular y la PC',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      _Section(
                        'En curso',
                        'Envío directo',
                        steel,
                        sending ? 1 : 0,
                        [if (sending) _Active(t)],
                      ),
                      _Section(
                        'Pendientes',
                        t.pcOnline
                            ? 'PC disponible'
                            : 'Esperando conexión con la PC',
                        t.pcOnline ? ok : champagne,
                        waiting.length,
                        [
                          for (final f in waiting)
                            _Pending(f, () => t.removePending(f)),
                        ],
                        action: canSend
                            ? TextButton(
                                onPressed: t.sendPending,
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                ),
                                child: const Text('Enviar'),
                              )
                            : null,
                      ),
                      _Section(
                        'Completadas',
                        'Entregadas a la PC',
                        ok,
                        t.completed.length,
                        [for (final d in t.completed) _Done(d)],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(
    this.title,
    this.tag,
    this.color,
    this.count,
    this.children, {
    this.action,
  });
  final String title, tag;
  final Color color;
  final int count;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, color: silver.withAlpha(25)),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(title, style: const TextStyle(fontSize: 13, color: text)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: color.withAlpha(40),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.ubuntuMono(fontSize: 12, color: color),
              ),
            ),
            const Spacer(),
            ?action,
            Text(tag, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
        const SizedBox(height: 4),
        if (children.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Sin transferencias',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          )
        else
          ...children,
      ],
    ),
  );
}

class _Active extends StatelessWidget {
  const _Active(this.t);
  final TransferController t;

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.ubuntuMono(fontSize: 12, color: muted);
    return Column(
      children: [
        Row(
          children: [
            const Icon(
              Icons.insert_drive_file_outlined,
              size: 18,
              color: silver,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t.currentName ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: text),
              ),
            ),
            Text(
              '${formatBytes(t.currentSize)} · ${formatBytes(t.speed.round())}/s',
              style: mono,
            ),
            IconButton(
              onPressed: t.cancel,
              tooltip: 'Cancelar',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.close, size: 16, color: muted),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: LinearProgressIndicator(
                value: t.currentProgress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(999),
                backgroundColor: surface,
                color: steel,
              ),
            ),
            const SizedBox(width: 8),
            Text('${(t.currentProgress * 100).round()}%', style: mono),
          ],
        ),
      ],
    );
  }
}

class _Pending extends StatelessWidget {
  const _Pending(this.item, this.onRemove);
  final QueuedFile item;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.ubuntuMono(fontSize: 12, color: muted);
    return Row(
      children: [
        const Icon(Icons.schedule, size: 16, color: champagne),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: text),
          ),
        ),
        const SizedBox(width: 8),
        Text(formatBytes(item.size), style: mono),
        const SizedBox(width: 8),
        const Text(
          'En cola en el celular',
          style: TextStyle(fontSize: 12, color: champagne),
        ),
        IconButton(
          onPressed: onRemove,
          tooltip: 'Quitar de la cola',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          icon: const Icon(Icons.close, size: 16, color: muted),
        ),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done(this.item);
  final DoneItem item;

  String when() {
    String two(int n) => n.toString().padLeft(2, '0');
    final now = DateTime.now(), d = item.time;
    final hm = '${two(d.hour)}:${two(d.minute)}';
    final today =
        d.year == now.year && d.month == now.month && d.day == now.day;
    return today ? 'Hoy · $hm' : '${two(d.day)}/${two(d.month)} · $hm';
  }

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.ubuntuMono(fontSize: 12, color: muted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, size: 16, color: ok),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: text),
            ),
          ),
          const SizedBox(width: 8),
          Text(formatBytes(item.size), style: mono),
          const SizedBox(width: 12),
          Text(when(), style: mono),
        ],
      ),
    );
  }
}
