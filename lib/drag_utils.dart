import 'dart:async';

import 'package:flutter/material.dart';

/// Tu dong cuon khi keo mot muc sat mep danh sach.
class AutoScroller {
  final ScrollController controller;
  final GlobalKey viewportKey;
  final Axis axis;
  AutoScroller(this.controller, this.viewportKey, {this.axis = Axis.vertical});

  Timer? _timer;
  Offset _pos = Offset.zero;

  void update(Offset globalPosition) {
    _pos = globalPosition;
    _timer ??= Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    final box = viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !controller.hasClients) return;
    final local = box.globalToLocal(_pos);
    final extent = axis == Axis.vertical ? box.size.height : box.size.width;
    final p = axis == Axis.vertical ? local.dy : local.dx;
    const edge = 70.0;
    double delta = 0;
    if (p < edge) {
      delta = -((edge - p) / edge).clamp(0.0, 1.0) * 16;
    } else if (p > extent - edge) {
      delta = ((p - (extent - edge)) / edge).clamp(0.0, 1.0) * 16;
    }
    if (delta != 0) {
      final pos = controller.position;
      controller.jumpTo((pos.pixels + delta).clamp(pos.minScrollExtent, pos.maxScrollExtent));
    }
  }
}

/// Hoan doi: dua phan tu co id [dragId] den vi tri cua [targetId], giu nguyen cac "o" thu tu.
/// Tra ve map id -> order moi chi cho nhung muc thay doi.
Map<String, double> reorderSlots<T>({
  required List<T> displayed,
  required String Function(T) idOf,
  required double Function(T) orderOf,
  required String dragId,
  required String targetId,
}) {
  final arranged = List<T>.of(displayed);
  final from = arranged.indexWhere((e) => idOf(e) == dragId);
  final to = arranged.indexWhere((e) => idOf(e) == targetId);
  if (from < 0 || to < 0 || from == to) return {};
  final item = arranged.removeAt(from);
  arranged.insert(to, item);
  final slots = displayed.map(orderOf).toList()..sort();
  final out = <String, double>{};
  for (var i = 0; i < arranged.length; i++) {
    final id = idOf(arranged[i]);
    final old = orderOf(displayed.firstWhere((e) => idOf(e) == id));
    if (slots[i] != old) out[id] = slots[i];
  }
  return out;
}

/// Boc mot muc co the giu de keo (dien thoai: cham giu; web: giu chuot trai) va tha len muc khac.
class DragSlot extends StatelessWidget {
  final String data;
  final String group; // chi cho tha trong cung nhom
  final Widget child;
  final double? width;
  final double? height;
  final void Function(String dragged, String target) onDrop;
  final AutoScroller? scroller;
  final bool enabled;

  const DragSlot({
    super.key,
    required this.data,
    required this.group,
    required this.child,
    required this.onDrop,
    this.width,
    this.height,
    this.scroller,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final feedback = Material(
      color: Colors.transparent,
      elevation: 8,
      borderRadius: BorderRadius.circular(14),
      child: Opacity(
        opacity: 0.92,
        child: width == null ? child : SizedBox(width: width, height: height, child: child),
      ),
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) =>
          d.data != '$group|$data' && d.data.startsWith('$group|'),
      onAcceptWithDetails: (d) => onDrop(d.data.substring(group.length + 1), data),
      builder: (context, candidates, _) {
        return Container(
          decoration: candidates.isEmpty
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF534AB7), width: 2.5),
                ),
          child: LongPressDraggable<String>(
            data: '$group|$data',
            feedback: feedback,
            childWhenDragging: Opacity(opacity: 0.3, child: child),
            onDragUpdate: (d) => scroller?.update(d.globalPosition),
            onDragEnd: (_) => scroller?.stop(),
            onDraggableCanceled: (_, __) => scroller?.stop(),
            child: child,
          ),
        );
      },
    );
  }
}

/// Vung nhan khi tha: chi la dich den (co vien tim khi dang keo qua).
class DropSlot extends StatelessWidget {
  final String data;
  final String group;
  final Widget child;
  final void Function(String dragged, String target) onDrop;
  const DropSlot({super.key, required this.data, required this.group, required this.child, required this.onDrop});

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => d.data != '$group|$data' && d.data.startsWith('$group|'),
      onAcceptWithDetails: (d) => onDrop(d.data.substring(group.length + 1), data),
      builder: (context, candidates, _) => Container(
        decoration: candidates.isEmpty
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF534AB7), width: 2.5),
              ),
        child: child,
      ),
    );
  }
}

/// Phan "tay nam": giu (dien thoai) hoac giu chuot trai (web) roi keo.
class DragHandle extends StatelessWidget {
  final String data;
  final String group;
  final Widget child;
  final Widget feedback;
  final AutoScroller? scroller;
  const DragHandle({
    super.key,
    required this.data,
    required this.group,
    required this.child,
    required this.feedback,
    this.scroller,
  });

  @override
  Widget build(BuildContext context) {
    return LongPressDraggable<String>(
      data: '$group|$data',
      feedback: Material(color: Colors.transparent, elevation: 8, borderRadius: BorderRadius.circular(12), child: feedback),
      childWhenDragging: Opacity(opacity: 0.4, child: child),
      onDragUpdate: (d) => scroller?.update(d.globalPosition),
      onDragEnd: (_) => scroller?.stop(),
      onDraggableCanceled: (_, __) => scroller?.stop(),
      child: child,
    );
  }
}
