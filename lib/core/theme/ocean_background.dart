import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Deep-sea backdrop behind every screen (SPEC 18): blue gradient, a web of
/// light like sun through water (caustics) and a few sparkles. Painted once
/// per size, never animated, so it costs no battery.
class OceanBackground extends StatelessWidget {
  const OceanBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: CustomPaint(painter: _OceanPainter())),
        child,
      ],
    );
  }
}

class _OceanPainter extends CustomPainter {
  const _OceanPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Ocean.top, Ocean.mid, Ocean.deep],
          stops: [0, 0.45, 1],
        ).createShader(rect),
    );

    final rnd = math.Random(7); // same pattern every time
    _caustics(canvas, size, rnd);
    _sparkles(canvas, size, rnd);
  }

  /// Light layer with dark cells cut out: what is left is the bright web.
  void _caustics(Canvas canvas, Size size, math.Random rnd) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Ocean.aqua.withValues(alpha: 0.30),
            Ocean.aqua.withValues(alpha: 0.12),
            Ocean.aqua.withValues(alpha: 0.04),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );

    final cut = Paint()
      ..blendMode = BlendMode.dstOut
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    // Smaller cells near the top, like looking across the water surface.
    var y = -20.0;
    while (y < size.height + 60) {
      final t = (y / size.height).clamp(0.0, 1.0);
      final step = ui.lerpDouble(34, 78, t)!;
      var x = -20.0 + rnd.nextDouble() * step * 0.5;
      while (x < size.width + 60) {
        final c = Offset(
          x + (rnd.nextDouble() - 0.5) * step * 0.35,
          y + (rnd.nextDouble() - 0.5) * step * 0.35,
        );
        canvas.drawPath(_blob(c, step * 0.47, rnd), cut);
        x += step;
      }
      y += step * 0.86;
    }
    canvas.restore();
  }

  /// A soft, irregular rounded cell.
  Path _blob(Offset c, double r, math.Random rnd) {
    const n = 7;
    final pts = <Offset>[
      for (var i = 0; i < n; i++)
        c +
            Offset.fromDirection(
              (i / n) * math.pi * 2 + rnd.nextDouble() * 0.4,
              r * (0.78 + rnd.nextDouble() * 0.3),
            ),
    ];
    final path = Path();
    Offset mid(Offset a, Offset b) =>
        Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final start = mid(pts.last, pts.first);
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < n; i++) {
      final p = pts[i];
      final m = mid(p, pts[(i + 1) % n]);
      path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
    }
    return path..close();
  }

  void _sparkles(Canvas canvas, Size size, math.Random rnd) {
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (var i = 0; i < 46; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        math.pow(rnd.nextDouble(), 1.4) * size.height, // more near the top
      );
      final gold = i % 9 == 0;
      final r = 0.8 + rnd.nextDouble() * (gold ? 2.2 : 1.6);
      final color = gold ? Ocean.gold : Colors.white;
      canvas.drawCircle(
        p,
        r * 2.4,
        glow..color = color.withValues(alpha: 0.28),
      );
      canvas.drawCircle(p, r, Paint()..color = color.withValues(alpha: 0.9));
    }
  }

  @override
  bool shouldRepaint(covariant _OceanPainter oldDelegate) => false;
}
