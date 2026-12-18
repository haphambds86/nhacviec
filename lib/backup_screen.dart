import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'models.dart';
import 'repo.dart';

class BackupScreen extends StatefulWidget {
  final Repo repo;
  const BackupScreen({super.key, required this.repo});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  String? _result;

  Future<String> _buildJson() async {
    final list = await widget.repo.getAll();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'nhacviec',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'reminders': list.map((r) => r.toBackup()).toList(),
    });
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      await job();
    } catch (e) {
      _result = 'Có lỗi: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _saveFile() => _run(() async {
        final text = await _buildJson();
        final name = 'nhacviec_sao_luu_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Lưu file sao lưu',
          fileName: name,
          bytes: Uint8List.fromList(utf8.encode(text)),
        );
        _result = path == null
            ? 'Đã tạo file sao lưu (nếu bạn không thấy hộp chọn nơi lưu, hãy thử nút "Sao chép nội dung").'
            : 'Đã lưu file sao lưu.';
      });

  Future<void> _copy() => _run(() async {
        await Clipboard.setData(ClipboardData(text: await _buildJson()));
        _result = 'Đã sao chép nội dung sao lưu. Hãy dán vào Ghi chú hoặc Notepad và lưu lại.';
      });

  Future<void> _restoreFile() => _run(() async {
        final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json'],
          withData: true,
        );
        final bytes = res?.files.single.bytes;
        if (bytes == null) return;
        _result = await _import(utf8.decode(bytes));
      });

  Future<void> _restorePaste() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dán nội dung sao lưu'),
        content: TextField(controller: c, maxLines: 10, minLines: 6),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Khôi phục')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async => _result = await _import(c.text));
  }

  String _key(Reminder r) =>
      '${r.title}|${r.schedules.map((s) => '${s.date} ${s.time} ${s.repeat}').join(';')}';

  Future<String> _import(String text) async {
    final data = jsonDecode(text);
    if (data is! Map || data['reminders'] is! List) {
      return 'File không đúng định dạng sao lưu của app.';
    }
    final existing = await widget.repo.getAll();
    final keys = existing.map(_key).toSet();
    var order = existing.isEmpty ? 0.0 : existing.last.order;
    final toAdd = <Reminder>[];
    var skipped = 0;
    for (final item in data['reminders'] as List) {
      order += 1;
      final r = Reminder.fromBackup(Map<String, dynamic>.from(item as Map), widget.repo.newId(), order);
      if (keys.contains(_key(r))) {
        skipped++;
        continue;
      }
      keys.add(_key(r));
      toAdd.add(r);
    }
    if (toAdd.isNotEmpty) await widget.repo.importMany(toAdd);
    return 'Đã thêm ${toAdd.length} nhắc việc, bỏ qua $skipped việc trùng.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sao lưu / Khôi phục')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Sao lưu', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        FilledButton.icon(
            onPressed: _busy ? null : _saveFile,
            icon: const Icon(Icons.save_alt),
            label: const Text('Lưu ra file (.json)')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: _busy ? null : _copy,
            icon: const Icon(Icons.copy),
            label: const Text('Sao chép nội dung')),
        const Divider(height: 32),
        const Text('Khôi phục', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Các việc trong file sẽ được thêm vào danh sách hiện có. Việc nào trùng sẽ bị bỏ qua, không xóa việc đang có.'),
        const SizedBox(height: 8),
        FilledButton.icon(
            onPressed: _busy ? null : _restoreFile,
            icon: const Icon(Icons.folder_open),
            label: const Text('Chọn file sao lưu')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: _busy ? null : _restorePaste,
            icon: const Icon(Icons.paste),
            label: const Text('Dán nội dung sao lưu')),
        if (_busy) const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
        if (_result != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(_result!, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ]),
    );
  }
}
