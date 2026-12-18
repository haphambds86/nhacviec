import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'alarm_service.dart';
import 'backup_screen.dart';
import 'edit_screen.dart';
import 'models.dart';
import 'recurrence.dart';
import 'repo.dart';
import 'util.dart';

enum StatusFilter { all, upcoming, past, done, off }

const Map<StatusFilter, String> _filterNames = {
  StatusFilter.all: 'Tất cả',
  StatusFilter.upcoming: 'Sắp tới',
  StatusFilter.past: 'Đã qua',
  StatusFilter.done: 'Đã xong',
  StatusFilter.off: 'Đã tắt',
};

class HomeScreen extends StatefulWidget {
  final User user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Repo repo;
  StreamSubscription<List<Reminder>>? _sub;
  final TextEditingController _search = TextEditingController();
  String _query = '';
  StatusFilter _status = StatusFilter.all;
  String _category = ''; // '' = tat ca nhom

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
    _search.dispose();
    super.dispose();
  }

  bool _match(Reminder r, DateTime now) {
    if (_category.isNotEmpty && r.category != _category) return false;
    if (_status != StatusFilter.all) {
      final st = statusOf(r, now);
      final want = {
        StatusFilter.upcoming: RStatus.upcoming,
        StatusFilter.past: RStatus.past,
        StatusFilter.done: RStatus.done,
        StatusFilter.off: RStatus.off,
      }[_status];
      if (st != want) return false;
    }
    if (_query.trim().isNotEmpty) {
      final q = fold(_query.trim());
      if (!fold(r.title).contains(q) && !fold(r.note).contains(q)) return false;
    }
    return true;
  }

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(children: [
        TextField(
          controller: _search,
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search),
            hintText: 'Tìm trong nội dung và ghi chú',
            border: const OutlineInputBorder(),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    })),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in StatusFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(_filterNames[f]!),
                  selected: _status == f,
                  onSelected: (_) => setState(() => _status = f),
                ),
              ),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: const Text('Mọi nhóm'),
                selected: _category.isEmpty,
                onSelected: (_) => setState(() => _category = ''),
              ),
            ),
            for (final c in kCategories)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(c),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = _category == c ? '' : c),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhắc việc'),
        actions: [
          if (MediaQuery.of(context).size.width > 520)
            Center(
                child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(user.email ?? '', style: const TextStyle(fontSize: 12)),
            )),
          IconButton(
            tooltip: 'Sao lưu / Khôi phục',
            icon: const Icon(Icons.backup),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => BackupScreen(repo: repo))),
          ),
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
      body: Column(children: [
        _filters(),
        Expanded(
          child: StreamBuilder<List<Reminder>>(
            stream: repo.watch(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(child: Text('Lỗi tải dữ liệu: ${snap.error}'));
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final all = snap.data!;
              if (all.isEmpty) {
                return const Center(
                    child: Text('Chưa có nhắc việc nào.\nBấm "Thêm nhắc việc" để bắt đầu.',
                        textAlign: TextAlign.center));
              }
              final now = DateTime.now();
              final items = all.where((r) => _match(r, now)).toList();
              if (items.isEmpty) {
                return const Center(child: Text('Không có nhắc việc nào khớp bộ lọc.'));
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 88),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final r = items[i];
                  final isDone = statusOf(r, now) == RStatus.done;
                  return _ReminderCard(
                    reminder: r,
                    now: now,
                    isDone: isDone,
                    onUp: i > 0 ? () => repo.swap(r, items[i - 1]) : null,
                    onDown: i < items.length - 1 ? () => repo.swap(r, items[i + 1]) : null,
                    onToggle: (v) => repo.setEnabled(r, v),
                    onDone: () => isDone ? repo.reopen(r) : repo.markReminderDone(r),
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
                            TextButton(
                                onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
                            FilledButton(
                                onPressed: () => Navigator.pop(c, true), child: const Text('Xóa')),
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
        ),
      ]),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final DateTime now;
  final bool isDone;
  final VoidCallback? onUp, onDown;
  final VoidCallback onEdit, onDelete, onDone;
  final ValueChanged<bool> onToggle;

  const _ReminderCard({
    required this.reminder,
    required this.now,
    required this.isDone,
    required this.onUp,
    required this.onDown,
    required this.onEdit,
    required this.onDelete,
    required this.onDone,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final r = reminder;
    final dim = (r.enabled && !isDone) ? 1.0 : 0.5;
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
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          decoration: isDone ? TextDecoration.lineThrough : null)),
                ),
              ),
              Switch(value: r.enabled, onChanged: onToggle),
            ]),
            if (r.category.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Opacity(
                  opacity: dim,
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.label_outline, size: 16),
                    label: Text(r.category),
                  ),
                ),
              ),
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
                    avatar: Icon(
                        s.repeat != 'none'
                            ? Icons.repeat
                            : (s.enabled ? Icons.alarm_on : Icons.alarm_off),
                        size: 16),
                    label: Text(chipText(s, now)),
                  ),
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              IconButton(
                  tooltip: isDone ? 'Mở lại' : 'Đã xong',
                  icon: Icon(isDone ? Icons.undo : Icons.check_circle_outline),
                  onPressed: onDone),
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
