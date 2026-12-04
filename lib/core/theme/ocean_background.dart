import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Deep-sea backdrop behind every screen (SPEC 18): blue gradient, a web of
/// light like sun through water (caustics) and a few sparkles. The light web
/// is computed once per app start in a background isolate and never
/// animated, so it costs no battery.
class OceanBackground extends StatefulWidget {
  const OceanBackground({super.key, required this.child});
  final Widget child;

  @override
  State<OceanBackground> createState() => _OceanBackgroundState();
}

class _OceanBackgroundState extends State<OceanBackground> {
  static Future<ui.Image>? _web; // shared, built once
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    (_web ??= _buildWeb()).then((img) {
      if (mounted) setState(() => _image = img);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: _OceanPainter(_image))),
        widget.child,
      ],
    );
  }
}

// Size of the light texture; stretched (smoothly) to the screen.
const _w = 300;
const _h = 660;

Future<ui.Image> _buildWeb() async {
  final pixels = await Isolate.run(_webPixels);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    _w,
    _h,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}

/// Caustics = thin bright lines where two water "cells" meet. For each pixel
/// we take the distance to the nearest and second-nearest random point
/// (Worley noise); where both are almost equal we are on a cell border.
Uint8List _webPixels() {
  const cell = 38.0; // texture pixels per cell
  final rnd = math.Random(11);
  final cols = (_w / cell).ceil() + 3;
  final rows = (_h * 1.25 / cell).ceil() + 3;
  final pts = List.generate(
    rows * cols,
    (_) => (rnd.nextDouble(), rnd.nextDouble()),
  );
  final out = Uint8List(_w * _h * 4);
  const r = 0x9F, g = 0xE4, b = 0xFF; // light aqua

  for (var y = 0; y < _h; y++) {
    final t = y / _h; // 0 top .. 1 bottom
    // Brighter near the top, fading towards the bottom (content stays legible).
    final fade = 0.75 * math.pow(1 - t, 1.3) + 0.12;
    for (var x = 0; x < _w; x++) {
      // Gentle wobble so borders curve like water.
      final px = x + 5 * math.sin(y / 17.0) + 3 * math.sin(y / 7.3 + x / 29.0);
      final py = y * 1.18 + 5 * math.sin(x / 19.0);
      final gx = (px / cell).floor();
      final gy = (py / cell).floor();
      var d1 = 1e9, d2 = 1e9;
      for (var j = -1; j <= 1; j++) {
        final cy = gy + j;
        if (cy < -1 || cy >= rows - 1) continue;
        for (var i = -1; i <= 1; i++) {
          final cx = gx + i;
          if (cx < -1 || cx >= cols - 1) continue;
          final p = pts[(cy + 1) * cols + (cx + 1)];
          final dx = (cx + p.$1) * cell - px;
          final dy = (cy + p.$2) * cell - py;
          final d = dx * dx + dy * dy;
          if (d < d1) {
            d2 = d1;
            d1 = d;
          } else if (d < d2) {
            d2 = d;
          }
        }
      }
      final edge = math.sqrt(d2) - math.sqrt(d1); // 0 on a border
      var v = 1 - (edge / 3.2);
      if (v < 0) v = 0;
      v = v * v * fade;
      // Pixels are premultiplied: colour channels scaled by alpha.
      if (v > 1) v = 1;
      final o = (y * _w + x) * 4;
      out[o] = (r * v).toInt();
      out[o + 1] = (g * v).toInt();
      out[o + 2] = (b * v).toInt();
      out[o + 3] = (v * 255).toInt();
    }
  }
  return out;
}

class _OceanPainter extends CustomPainter {
  const _OceanPainter(this.web);
  final ui.Image? web;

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
    final img = web;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        rect,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    _sparkles(canvas, size);
  }

  void _sparkles(Canvas canvas, Size size) {
    final rnd = math.Random(7); // same spots every time
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (var i = 0; i < 26; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        math.pow(rnd.nextDouble(), 1.6) * size.height, // more near the top
      );
      final gold = i % 6 == 0;
      final r = 0.7 + rnd.nextDouble() * (gold ? 1.8 : 1.2);
      final color = gold ? Ocean.gold : Colors.white;
      canvas.drawCircle(p, r * 3, glow..color = color.withValues(alpha: 0.35));
      canvas.drawCircle(p, r, Paint()..color = color.withValues(alpha: 0.85));
    }
  }

  @override
  bool shouldRepaint(covariant _OceanPainter oldDelegate) =>
      oldDelegate.web != web;
}
