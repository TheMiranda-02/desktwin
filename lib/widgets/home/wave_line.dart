import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';

class WaveLine extends StatefulWidget {
  const WaveLine({super.key, required this.playing, required this.progress});
  final bool playing;
  final double progress;
  @override
  State<WaveLine> createState() => _WaveLineState();
}

class _WaveLineState extends State<WaveLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) anim.repeat();
  }

  @override
  void didUpdateWidget(WaveLine old) {
    super.didUpdateWidget(old);
    widget.playing ? anim.repeat() : anim.stop();
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: anim,
      builder: (_, _) =>
          CustomPaint(painter: _WavePainter(widget.progress, anim.value)),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.progress, this.shift);
  final double progress, shift;

  static const leds = [
    Color(0xFF22D3EE), // turquesa
    Color(0xFF34D399), // verde
    Color(0xFFFBBF24), // ámbar
    Color(0xFFFF897D), // coral
    Color(0xFF22D3EE),
  ];

  double y(double x, Size s) =>
      s.height / 2 + sin(x / s.width * pi * 6) * s.height * 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, y(0, size));
    for (double x = 2; x <= size.width; x += 2) {
      path.lineTo(x, y(x, size));
    }
    Paint stroke() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, stroke()..color = muted.withAlpha(70));

    final start = shift * size.width;
    final colors = ui.Gradient.linear(
      Offset(start, 0),
      Offset(start + size.width, 0),
      leds,
      [0, 0.25, 0.5, 0.75, 1],
      TileMode.repeated,
    );
    final px = size.width * progress;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, px, size.height));
    canvas.drawPath(path, stroke()..shader = colors);
    canvas.restore();
    canvas.drawCircle(Offset(px, y(px, size)), 5, Paint()..color = text);
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.shift != shift || old.progress != progress;
}
