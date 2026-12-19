import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Thu nho nhe khi dang cham vao, tha ra thi tro lai (hieu ung bam nut).
class PressScale extends StatefulWidget {
  final Widget child;
  final double scale;
  final bool enabled;
  const PressScale({super.key, required this.child, this.scale = 0.93, this.enabled = true});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (mounted && widget.enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// IconButton co hieu ung bam + rung nhe.
class PIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double? iconSize;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;
  final VisualDensity? visualDensity;
  final Color? color;

  const PIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconSize,
    this.padding,
    this.constraints,
    this.visualDensity,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return PressScale(
      scale: 0.78,
      enabled: onPressed != null,
      child: IconButton(
        icon: icon,
        tooltip: tooltip,
        iconSize: iconSize,
        padding: padding,
        constraints: constraints,
        visualDensity: visualDensity,
        color: color,
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
      ),
    );
  }
}

/// Nut tron "Them ..." co hieu ung bam.
class PFab extends StatelessWidget {
  final Widget icon;
  final Widget label;
  final VoidCallback onPressed;
  const PFab({super.key, required this.icon, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return PressScale(
      scale: 0.9,
      child: FloatingActionButton.extended(icon: icon, label: label, onPressed: onPressed),
    );
  }
}
