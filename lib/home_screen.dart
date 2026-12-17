import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'alarm_service.dart';
import 'edit_screen.dart';
import 'models.dart';
import 'repo.dart';

class HomeScreen extends StatefulWidget {
  final User user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Repo repo;
  StreamSubscription<List<Reminder>>? _sub;

  @override
  void initState() {
    super.initState();
    repo = Repo(widget.user.uid);
    AlarmService.requestAll();
    // Moi khi du lieu thay doi (tu may tinh hoac dien thoai) -> cap nhat lai bao thuc tren may.
    _sub = repo.watch().listen(AlarmService.sync);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhắc việc'),
        actions: [
          Center(
              child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(user.email ?? '', style: const TextStyle(fontSize: 12)),
          )),
          if (!kIsWeb)
            IconButton(
              tooltip: 'Cài đặt chuông',
              icon: const Icon(Icons.settings),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => buildSettingsPage())),
            ),
          IconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Thêm nhắc việc'),
        onPressed: () async {
          final list = await repo.watch().first;
          final maxOrder = list.isEmpty ? 0.0 : list.last.order;
          if (!context.mounted) return;
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => EditScreen(
                      repo: repo,
                      reminder: Reminder(id: repo.newId(), order: maxOrder + 1),
                      isNew: true)));
        },
      ),
      body: StreamBuilder<List<Reminder>>(
        stream: repo.watch(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Lỗi tải dữ liệu: ${snap.error}'));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return const Center(child: Text('Chưa có nhắc việc nào.\nBấm "Thêm nhắc việc" để bắt đầu.',
                textAlign: TextAlign.center));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final r = items[i];
              return _ReminderCard(
                reminder: r,
                onUp: i > 0 ? () => repo.swap(r, items[i - 1]) : null,
                onDown: i < items.length - 1 ? () => repo.swap(r, items[i + 1]) : null,
                onToggle: (v) => repo.setEnabled(r, v),
                onEdit: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => EditScreen(repo: repo, reminder: r, isNew: false))),
                onDelete: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Xóa nhắc việc?'),
                      content: Text(r.title.isEmpty ? '(không có tiêu đề)' : r.title),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xóa')),
                      ],
                    ),
                  );
                  if (ok == true) await repo.delete(r);
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final VoidCallback? onUp, onDown;
  final VoidCallback onEdit, onDelete;
  final ValueChanged<bool> onToggle;

  const _ReminderCard({
    required this.reminder,
    required this.onUp,
    required this.onDown,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final r = reminder;
    final dim = r.enabled ? 1.0 : 0.5;
    return Card(
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Opacity(
                  opacity: dim,
                  child: Text(r.title.isEmpty ? '(không có tiêu đề)' : r.title,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              ),
              Switch(value: r.enabled, onChanged: onToggle),
            ]),
            if (r.note.isNotEmpty)
              Opacity(
                opacity: dim,
                child: Text(r.note, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            const SizedBox(height: 6),
            Opacity(
              opacity: dim,
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                for (final s in r.schedules)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(s.enabled ? Icons.alarm_on : Icons.alarm_off, size: 16),
                    label: Text('${s.displayDate}  ${s.time}'),
                  ),
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              IconButton(tooltip: 'Lên', icon: const Icon(Icons.arrow_upward), onPressed: onUp),
              IconButton(tooltip: 'Xuống', icon: const Icon(Icons.arrow_downward), onPressed: onDown),
              IconButton(tooltip: 'Sửa', icon: const Icon(Icons.edit), onPressed: onEdit),
              IconButton(tooltip: 'Xóa', icon: const Icon(Icons.delete_outline), onPressed: onDelete),
            ]),
          ]),
        ),
      ),
    );
  }
}
