import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'alarm_service.dart';
import 'backup_screen.dart';
import 'catalog.dart';
import 'categories_screen.dart';
import 'drag_utils.dart';
import 'edit_screen.dart';
import 'models.dart';
import 'note_edit_screen.dart';
import 'press.dart';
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
  final Repo repo;
  final String spaceName;
  final VoidCallback onSpaces;
  const HomeScreen(
      {super.key,
      required this.user,
      required this.repo,
      required this.spaceName,
      required this.onSpaces});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Repo repo;
  StreamSubscription<List<Category>>? _catSub;
  StreamSubscription<List<Note>>? _noteSub;
  StreamSubscription<Map<String, dynamic>>? _prefSub;
  List<Category> _cats = [];
  Map<String, Note> _notes = {};
  bool _manual = false; // true: theo thu tu nguoi dung keo tha
  List<StatusFilter> _statusOrder = [
    StatusFilter.upcoming,
    StatusFilter.past,
    StatusFilter.done,
    StatusFilter.off,
  ];
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final ScrollController _statusScroll = ScrollController();
  final ScrollController _catScroll = ScrollController();
  final GlobalKey _listKey = GlobalKey();
  final GlobalKey _statusKey = GlobalKey();
  final GlobalKey _catKey = GlobalKey();
  late final AutoScroller _listScroller = AutoScroller(_scroll, _listKey);
  late final AutoScroller _statusScroller = AutoScroller(_statusScroll, _statusKey, axis: Axis.horizontal);
  late final AutoScroller _catScroller = AutoScroller(_catScroll, _catKey, axis: Axis.horizontal);
  String _query = '';
  StatusFilter _status = StatusFilter.all;
  String _category = ''; // '' = tat ca nhom

  @override
  void initState() {
    super.initState();
    repo = widget.repo;
    repo.ensureCategoriesSeeded();
    _catSub = repo.watchCategories().listen((c) {
      if (mounted) setState(() => _cats = c);
    });
    _noteSub = repo.watchNotes().listen((l) {
      _notes = {
        for (final n in l)
          if (!n.deleted) n.id: n
      };
      if (mounted) setState(() {});
    });
    _prefSub = repo.watchPrefs().listen((p) {
      final order = p['statusOrder'];
      final names = order is List ? order.map((e) => e.toString()).toList() : <String>[];
      final list = <StatusFilter>[
        for (final n in names)
          ...StatusFilter.values.where((f) => f.name == n && f != StatusFilter.all),
      ];
      for (final f in [StatusFilter.upcoming, StatusFilter.past, StatusFilter.done, StatusFilter.off]) {
        if (!list.contains(f)) list.add(f);
      }
      if (mounted) {
        setState(() {
          _manual = p['sortManual'] == true;
          _statusOrder = list;
        });
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _catSub?.cancel();
    _noteSub?.cancel();
    _prefSub?.cancel();
    _search.dispose();
    _scroll.dispose();
    _statusScroll.dispose();
    _catScroll.dispose();
    _listScroller.stop();
    _statusScroller.stop();
    _catScroller.stop();
    super.dispose();
  }

  Category? _catOf(String name) {
    for (final c in _cats) {
      if (c.name == name) return c;
    }
    return null;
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

  // ---------- keo tha ----------
  void _moveReminder(String dragId, String targetId, List<Reminder> displayed, List<Reminder> all, DateTime now) {
    final orders = <String, double>{};
    if (_manual) {
      for (final r in all) {
        orders[r.id] = r.order;
      }
    } else {
      // Lan keo dau tien: chot thu tu tu dong hien tai lam thu tu goc.
      final seq = sortByTime(all, now);
      for (var i = 0; i < seq.length; i++) {
        orders[seq[i].id] = (i + 1).toDouble();
      }
    }
    final arranged = List<Reminder>.of(displayed);
    final from = arranged.indexWhere((r) => r.id == dragId);
    final to = arranged.indexWhere((r) => r.id == targetId);
    if (from < 0 || to < 0 || from == to) return;
    final item = arranged.removeAt(from);
    arranged.insert(to, item);
    final slots = displayed.map((r) => orders[r.id]!).toList()..sort();
    for (var i = 0; i < arranged.length; i++) {
      orders[arranged[i].id] = slots[i];
    }
    final diff = {
      for (final r in all)
        if (orders[r.id] != r.order) r.id: orders[r.id]!
    };
    if (diff.isNotEmpty) repo.setReminderOrders(diff);
    if (!_manual) repo.setPref('sortManual', true);
  }

  void _moveStatus(String dragName, String targetName) {
    final list = _statusOrder.map((f) => f.name).toList();
    final from = list.indexOf(dragName);
    final to = list.indexOf(targetName);
    if (from < 0 || to < 0 || from == to) return;
    final item = list.removeAt(from);
    list.insert(to, item);
    repo.setPref('statusOrder', list);
  }

  void _moveCategory(String dragId, String targetId) {
    final diff = reorderSlots<Category>(
      displayed: _cats,
      idOf: (c) => c.id,
      orderOf: (c) => c.order,
      dragId: dragId,
      targetId: targetId,
    );
    if (diff.isNotEmpty) repo.setCategoryOrders(diff);
  }

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Column(children: [
        TextField(
          controller: _search,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            prefixIcon: const Icon(Icons.search),
            hintText: 'Tìm trong nội dung và ghi chú',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            suffixIcon: _query.isEmpty
                ? null
                : PIconButton(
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
          key: _statusKey,
          controller: _statusScroll,
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PressScale(child: _statusChip(StatusFilter.all)),
            ),
            for (final f in _statusOrder)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: DragSlot(
                  group: 'status',
                  data: f.name,
                  scroller: _statusScroller,
                  onDrop: _moveStatus,
                  child: PressScale(child: _statusChip(f)),
                ),
              ),
          ]),
        ),
        SingleChildScrollView(
          key: _catKey,
          controller: _catScroll,
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PressScale(
                child: ChoiceChip(
                  label: const Text('Mọi nhóm'),
                  selected: _category.isEmpty,
                  onSelected: (_) => setState(() => _category = ''),
                ),
              ),
            ),
            for (final c in _cats)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: DragSlot(
                  group: 'cat',
                  data: c.id,
                  scroller: _catScroller,
                  onDrop: _moveCategory,
                  child: PressScale(
                    child: ChoiceChip(
                      avatar: CatIcon(c.icon, size: 16, color: catColorOf(c).fg),
                      label: Text(c.name, style: TextStyle(color: catColorOf(c).fg)),
                      selected: _category == c.name,
                      backgroundColor: catColorOf(c).bg,
                      selectedColor: catColorOf(c).bg,
                      checkmarkColor: catColorOf(c).fg,
                      side: BorderSide(
                          color: _category == c.name ? catColorOf(c).accent : Colors.transparent, width: 2.5),
                      onSelected: (_) =>
                          setState(() => _category = _category == c.name ? '' : c.name),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        if (_manual)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              const Icon(Icons.pan_tool_alt_outlined, size: 16),
              const SizedBox(width: 6),
              const Expanded(child: Text('Đang sắp xếp thủ công', style: TextStyle(fontSize: 13))),
              PressScale(
                child: TextButton.icon(
                  onPressed: () => repo.setPref('sortManual', false),
                  icon: const Icon(Icons.auto_mode, size: 18),
                  label: const Text('Về tự động'),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _statusChip(StatusFilter f) => ChoiceChip(
        label: Text(_filterNames[f]!),
        selected: _status == f,
        selectedColor: kPurple,
        labelStyle: TextStyle(color: _status == f ? Colors.white : null),
        checkmarkColor: Colors.white,
        onSelected: (_) => setState(() => _status = f),
      );

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const Icon(Icons.alarm_on),
          const SizedBox(width: 8),
          Flexible(
              child: Text(widget.spaceName.isEmpty ? 'Nhắc việc' : 'Nhắc việc · ${widget.spaceName}',
                  overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          if (MediaQuery.of(context).size.width > 620)
            Center(
                child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(user.email ?? '', style: const TextStyle(fontSize: 12)),
            )),
          PIconButton(
            tooltip: 'Danh sách chung',
            icon: Icon(widget.spaceName.isEmpty ? Icons.group_outlined : Icons.groups),
            onPressed: widget.onSpaces,
          ),
          PIconButton(
            tooltip: 'Quản lý nhóm',
            icon: const Icon(Icons.label_outline),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => CategoriesScreen(repo: repo))),
          ),
          PIconButton(
            tooltip: 'Sao lưu / Khôi phục',
            icon: const Icon(Icons.backup_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => BackupScreen(repo: repo))),
          ),
          if (!kIsWeb)
            PIconButton(
              tooltip: 'Cài đặt chuông',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => buildSettingsPage())),
            ),
          PIconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      floatingActionButton: PFab(
        icon: const Icon(Icons.add),
        label: const Text('Thêm nhắc việc'),
        onPressed: () async {
          final list = await repo.watch().first;
          final maxOrder = list.isEmpty ? 0.0 : list.map((r) => r.order).reduce((a, b) => a > b ? a : b);
          if (!context.mounted) return;
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => EditScreen(
                      repo: repo,
                      categories: _cats,
                      reminder: Reminder(id: repo.newId(), order: maxOrder + 1),
                      isNew: true)));
        },
      ),
      body: Column(children: [
        _filters(),
        Expanded(
          child: Container(
            key: _listKey,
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
                final filtered = all.where((r) => _match(r, now)).toList();
                final items = _manual
                    ? (List<Reminder>.of(filtered)..sort((a, b) => a.order.compareTo(b.order)))
                    : sortByTime(filtered, now);
                if (items.isEmpty) {
                  return const Center(child: Text('Không có nhắc việc nào khớp bộ lọc.'));
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 88),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final r = items[i];
                    final st = statusOf(r, now);
                    final isDone = st == RStatus.done;
                    final card = PressScale(
                      scale: 0.985,
                      child: _ReminderCard(
                        reminder: r,
                        cat: _catOf(r.category),
                        note: _notes[r.noteId],
                        onOpenNote: _notes[r.noteId] == null
                            ? null
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => NoteEditScreen(
                                        repo: repo,
                                        note: _notes[r.noteId]!,
                                        isNew: false,
                                        categories: _cats))),
                        now: now,
                        status: st,
                        onToggle: (v) => repo.setEnabled(r, v),
                        onDone: () => isDone ? repo.reopen(r) : repo.markReminderDone(r),
                        onEdit: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    EditScreen(repo: repo, categories: _cats, reminder: r, isNew: false))),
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
                      ),
                    );
                    return LayoutBuilder(
                      builder: (context, cons) => DragSlot(
                        group: 'rem',
                        data: r.id,
                        width: cons.maxWidth,
                        scroller: _listScroller,
                        onDrop: (d, t) => _moveReminder(d, t, items, all, now),
                        child: card,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final Category? cat;
  final Note? note;
  final VoidCallback? onOpenNote;
  final DateTime now;
  final RStatus status;
  final VoidCallback onEdit, onDelete, onDone;
  final ValueChanged<bool> onToggle;

  const _ReminderCard({
    required this.reminder,
    required this.cat,
    required this.note,
    required this.onOpenNote,
    required this.now,
    required this.status,
    required this.onEdit,
    required this.onDelete,
    required this.onDone,
    required this.onToggle,
  });

  void _showAll(BuildContext context, List<Schedule> list) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Tất cả giờ nhắc', style: Theme.of(ctx).textTheme.titleMedium),
          ),
          for (final s in list)
            ListTile(
              dense: true,
              leading: Icon(s.repeat != 'none' ? Icons.repeat : (s.enabled ? Icons.alarm_on : Icons.alarm_off)),
              title: Text(chipText(s, now)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = reminder;
    final isDone = status == RStatus.done;
    final dim = (r.enabled && !isDone) ? 1.0 : 0.55;
    final cc = catColorOf(cat);
    final next = nextOfReminder(r, now);
    // Gon: chi hien 2 gio nhac gan nhat, con lai gom vao "+N gio nhac".
    final sorted = [...r.schedules]..sort((a, b) {
        final na = nextOccurrence(a, now);
        final nb = nextOccurrence(b, now);
        if (na == null && nb == null) return 0;
        if (na == null) return 1;
        if (nb == null) return -1;
        return na.compareTo(nb);
      });
    final shown = sorted.take(2).toList();
    final more = sorted.length - shown.length;

    String timeText;
    String subText;
    Color timeColor = kPurple;
    if (isDone) {
      timeText = 'Đã xong';
      subText = '';
      timeColor = const Color(0xFF3B6D11);
    } else if (next != null) {
      timeText = DateFormat('HH:mm').format(next);
      subText = relDay(next, now);
    } else {
      timeText = r.enabled ? 'Đã qua' : 'Đã tắt';
      subText = '';
      timeColor = Colors.grey;
    }

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: kRed, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Opacity(
              opacity: dim,
              child: Row(children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: cc.bg,
                  child: cat == null ? const AppLogo(size: 26) : CatIcon(cat!.icon, color: cc.fg, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.title.isEmpty ? '(không có tiêu đề)' : r.title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            decoration: isDone ? TextDecoration.lineThrough : null)),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(timeText,
                              style: TextStyle(
                                  fontSize: isDone || next == null ? 15 : 24,
                                  fontWeight: FontWeight.w600,
                                  color: timeColor)),
                          if (subText.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(subText, style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ]),
                  ]),
                ),
              ]),
            ),
            if (r.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Opacity(
                  opacity: dim,
                  child: Text(r.note, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
            const SizedBox(height: 4),
            Opacity(
              opacity: dim,
              child: Wrap(spacing: 6, runSpacing: 2, children: [
                for (final s in shown)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: const Color(0xFFEEEDFE),
                    side: const BorderSide(color: kRed, width: 1.5),
                    labelStyle: const TextStyle(color: Color(0xFF3C3489), fontSize: 12),
                    avatar: Icon(
                        s.repeat != 'none'
                            ? Icons.repeat
                            : (s.enabled ? Icons.alarm_on : Icons.alarm_off),
                        size: 16,
                        color: const Color(0xFF3C3489)),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(chipText(s, now), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                if (more > 0)
                  PressScale(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: const Color(0xFFEEEDFE),
                      side: BorderSide.none,
                      avatar: const Icon(Icons.more_horiz, size: 16, color: Color(0xFF3C3489)),
                      labelStyle: const TextStyle(color: Color(0xFF3C3489), fontSize: 12),
                      label: Text('+$more giờ nhắc'),
                      onPressed: () => _showAll(context, sorted),
                    ),
                  ),
                if (note != null)
                  PressScale(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: const Color(0xFFFAEEDA),
                      side: BorderSide.none,
                      avatar: const Icon(Icons.sticky_note_2_outlined, size: 16, color: Color(0xFF854F0B)),
                      labelStyle: const TextStyle(color: Color(0xFF854F0B), fontSize: 12),
                      label: Text('Ghi chú: ${note!.displayTitle}', overflow: TextOverflow.ellipsis),
                      onPressed: onOpenNote,
                    ),
                  ),
              ]),
            ),
            Row(children: [
              const SizedBox(width: 4),
              Switch(value: r.enabled, onChanged: onToggle),
              if (cat != null)
                Expanded(
                  child: Text(cat!.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cc.accent, fontSize: 12)),
                )
              else
                const Spacer(),
              PIconButton(
                  tooltip: isDone ? 'Mở lại' : 'Đã xong',
                  icon: Icon(isDone ? Icons.undo : Icons.check_circle_outline),
                  onPressed: onDone),
              PIconButton(tooltip: 'Sửa', icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
              PIconButton(tooltip: 'Xóa', icon: const Icon(Icons.delete_outline), onPressed: onDelete),
            ]),
          ]),
        ),
      ),
    );
  }
}
