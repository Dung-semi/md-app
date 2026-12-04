import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Light vibration used for the main actions (shoot, like, send).
void tapHaptic() => HapticFeedback.lightImpact();

/// Shrinks its child a little while a finger is down, so big buttons feel
/// pressed. Purely visual: taps are still handled by the child.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = 0.9});
  final Widget child;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
