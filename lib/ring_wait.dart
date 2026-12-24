import 'dart:async';

import 'package:flutter/material.dart';

/// Hien ngay man hinh tim "Dang mo chuong" khi app duoc mo vi den gio nhac,
/// de khong lo giao dien chinh trong luc cho man hinh chuong that.
class RingWait extends StatefulWidget {
  final Map<String, dynamic> info; // at, t, lead
  final Widget next; // giao dien chinh, dung khi qua lau khong thay chuong
  const RingWait({super.key, required this.info, required this.next});

  @override
  State<RingWait> createState() => _RingWaitState();
}

class _RingWaitState extends State<RingWait> {
  bool _timeout = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 7), () {
      if (mounted) setState(() => _timeout = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_timeout) return widget.next;
    final lead = ((widget.info['lead'] ?? 0) as num) > 0;
    final title = (widget.info['t'] ?? '').toString();
    return Scaffold(
      backgroundColor: const Color(0xFF26215C),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(lead ? Icons.notifications_active : Icons.alarm, size: 72, color: Colors.white),
              if (lead) const Text('Sắp đến giờ', style: TextStyle(fontSize: 20, color: Colors.white70)),
              Text((widget.info['at'] ?? '').toString(),
                  style: const TextStyle(fontSize: 64, color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(title.isEmpty ? 'Nhắc việc' : title,
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, color: Colors.white)),
              const SizedBox(height: 28),
              const SizedBox(
                  width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white54)),
            ]),
          ),
        ),
      ),
    );
  }
}
