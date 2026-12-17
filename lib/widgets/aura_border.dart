import 'package:material_ui/material_ui.dart';

class AuraBorder extends StatefulWidget {
  const AuraBorder({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<AuraBorder> createState() => _AuraBorderState();
}

class _AuraBorderState extends State<AuraBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  ); // velocidad

  @override
  void initState() {
    super.initState();
    if (widget.active) anim.repeat();
  }

  @override
  void didUpdateWidget(AuraBorder old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      widget.active ? anim.repeat() : anim.stop();
    }
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      foregroundPainter: widget.active ? _AuraPainter(anim) : null,
      child: widget.child,
    ),
  );
}

class _AuraPainter extends CustomPainter {
  _AuraPainter(this.anim) : super(repaint: anim);
  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
      );
    final metric = road.computeMetrics().first;
    final total = metric.length;
    final start = anim.value * total;
    final length = total * 0.25; // largo de la luz

    final light = metric.extractPath(start, start + length);
    if (start + length > total) {
      light.addPath(metric.extractPath(0, start + length - total), Offset.zero);
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF22D3EE); // color de la luz

    canvas.drawPath(
      light,
      paint
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      light,
      paint
        ..strokeWidth = 2
        ..maskFilter = null,
    );
  }

  @override
  bool shouldRepaint(_AuraPainter old) => false;
}
