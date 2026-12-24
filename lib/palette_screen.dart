import 'package:flutter/material.dart';

import 'catalog.dart';
import 'models.dart';
import 'press.dart';
import 'repo.dart';

/// Quan ly bang mau va icon cua rieng ban: them, xoa, khoi phuc mac dinh.
class PaletteScreen extends StatelessWidget {
  final Repo repo;
  const PaletteScreen({super.key, required this.repo});

  Future<void> _addColor(BuildContext context, Palette p) async {
    var hsv = HSVColor.fromAHSV(1, 210, 0.6, 0.85);
    final hex = TextEditingController();
    String hexOf(Color c) => c.toARGB32().toRadixString(16).substring(2).toUpperCase();
    hex.text = hexOf(hsv.toColor());
    final picked = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Thêm màu'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                height: 56,
                decoration: BoxDecoration(
                    color: hsv.toColor(), borderRadius: BorderRadius.circular(12)),
              ),
              const SizedBox(height: 8),
              Row(children: [
                const SizedBox(width: 56, child: Text('Sắc')),
                Expanded(
                  child: Slider(
                    value: hsv.hue,
                    max: 359.9,
                    onChanged: (v) => setS(() {
                      hsv = hsv.withHue(v);
                      hex.text = hexOf(hsv.toColor());
                    }),
                  ),
                ),
              ]),
              Row(children: [
                const SizedBox(width: 56, child: Text('Đậm nhạt')),
                Expanded(
                  child: Slider(
                    value: hsv.saturation,
                    onChanged: (v) => setS(() {
                      hsv = hsv.withSaturation(v);
                      hex.text = hexOf(hsv.toColor());
                    }),
                  ),
                ),
              ]),
              Row(children: [
                const SizedBox(width: 56, child: Text('Sáng')),
                Expanded(
                  child: Slider(
                    value: hsv.value,
                    onChanged: (v) => setS(() {
                      hsv = hsv.withValue(v);
                      hex.text = hexOf(hsv.toColor());
                    }),
                  ),
                ),
              ]),
              TextField(
                controller: hex,
                decoration: const InputDecoration(labelText: 'Mã màu (6 ký tự, ví dụ 378ADD)', prefixText: '#'),
                onChanged: (v) {
                  final t = v.replaceAll('#', '').trim();
                  if (t.length == 6) {
                    final n = int.tryParse(t, radix: 16);
                    if (n != null) setS(() => hsv = HSVColor.fromColor(Color(0xFF000000 | n)));
                  }
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(ctx, hsv.toColor()), child: const Text('Thêm')),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final v = picked.toARGB32();
    if (!p.colors.contains(v)) {
      p.colors.add(v);
      repo.setPalette(p);
    }
  }

  Future<void> _addIcons(BuildContext context, Palette p) async {
    final sel = <String>{};
    final avail = kAllIcons.keys.where((k) => !p.icons.contains(k)).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Thêm icon'),
          content: SizedBox(
            width: 360,
            child: avail.isEmpty
                ? const Text('Bạn đã thêm hết các icon có sẵn.')
                : SingleChildScrollView(
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final k in avail)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setS(() => sel.contains(k) ? sel.remove(k) : sel.add(k)),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: sel.contains(k) ? const Color(0xFFEEEDFE) : null,
                              border: Border.all(
                                  color: sel.contains(k) ? kPurple : Colors.grey.shade400,
                                  width: sel.contains(k) ? 2.5 : 0.7),
                            ),
                            child: Icon(kAllIcons[k], color: sel.contains(k) ? kPurple : null),
                          ),
                        ),
                    ]),
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
                onPressed: sel.isEmpty ? null : () => Navigator.pop(ctx, true),
                child: Text('Thêm (${sel.length})')),
          ],
        ),
      ),
    );
    if (ok == true) {
      p.icons.addAll(sel);
      repo.setPalette(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Palette>(
      stream: repo.watchPalette(),
      builder: (context, snap) {
        final p = snap.data ?? defaultPalette();
        return Scaffold(
          appBar: AppBar(title: const Text('Màu sắc và icon của bạn')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            const Text(
                'Các màu và icon dưới đây xuất hiện khi bạn tạo nhóm hoặc ghi chú. Màu xóa đi sẽ nằm trong mục "Màu đã xóa" để khôi phục. Icon xóa đi vẫn còn trong kho icon, bấm "Thêm icon" để lấy lại. Bảng này dùng chung cho tất cả thiết bị của bạn.'),
            const SizedBox(height: 16),
            Text('Màu sắc', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in p.colors)
                Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: GestureDetector(
                      onTap: () {
                        p.colors.remove(c);
                        if (!p.trash.contains(c)) p.trash.add(c);
                        repo.setPalette(p);
                      },
                      child: const CircleAvatar(
                          radius: 9,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, size: 12, color: Colors.white)),
                    ),
                  ),
                ]),
            ]),
            const SizedBox(height: 8),
            PressScale(
              child: OutlinedButton.icon(
                onPressed: () => _addColor(context, p),
                icon: const Icon(Icons.add),
                label: const Text('Thêm màu'),
              ),
            ),
            if (p.trash.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Màu đã xóa (bấm để khôi phục)', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final c in p.trash)
                  GestureDetector(
                    onTap: () {
                      p.trash.remove(c);
                      if (!p.colors.contains(c)) p.colors.add(c);
                      repo.setPalette(p);
                    },
                    child: Opacity(
                      opacity: 0.6,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.black38)),
                        child: const Icon(Icons.restore, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
              ]),
            ],
            const SizedBox(height: 24),
            Text('Icon', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final k in p.icons)
                Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: Icon(catIcon(k)),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: GestureDetector(
                      onTap: () {
                        p.icons.remove(k);
                        repo.setPalette(p);
                      },
                      child: const CircleAvatar(
                          radius: 9,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, size: 12, color: Colors.white)),
                    ),
                  ),
                ]),
            ]),
            const SizedBox(height: 8),
            PressScale(
              child: OutlinedButton.icon(
                onPressed: () => _addIcons(context, p),
                icon: const Icon(Icons.add),
                label: const Text('Thêm icon'),
              ),
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: () => repo.setPalette(Palette(colors: defaultPalette().colors, icons: defaultPalette().icons, trash: p.trash)),
              icon: const Icon(Icons.restore),
              label: const Text('Khôi phục màu và icon mặc định'),
            ),
          ]),
        );
      },
    );
  }
}
