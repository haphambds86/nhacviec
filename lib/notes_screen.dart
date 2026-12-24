import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'catalog.dart';
import 'drag_utils.dart';
import 'models.dart';
import 'note_edit_screen.dart';
import 'press.dart';
import 'repo.dart';
import 'util.dart';

class NotesScreen extends StatefulWidget {
  final Repo repo;
  final String spaceName;
  final VoidCallback onSpaces;
  const NotesScreen({super.key, required this.repo, required this.spaceName, required this.onSpaces});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  StreamSubscription<List<Category>>? _catSub;
  StreamSubscription<List<Reminder>>? _remSub;
  List<Category> _cats = [];
  Map<String, int> _linkCount = {};
  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _viewKey = GlobalKey();
  late final AutoScroller _scroller = AutoScroller(_scroll, _viewKey);
  String _query = '';
  String _category = '';
  bool _purged = false;

  @override
  void initState() {
    super.initState();
    _catSub = widget.repo.watchCategories().listen((c) {
      if (mounted) setState(() => _cats = c);
    });
    _remSub = widget.repo.watch().listen((list) {
      final m = <String, int>{};
      for (final r in list) {
        if (r.noteId.isNotEmpty) m[r.noteId] = (m[r.noteId] ?? 0) + 1;
      }
      if (mounted) setState(() => _linkCount = m);
    });
  }

  @override
  void dispose() {
    _catSub?.cancel();
    _remSub?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Category? _catOf(String name) {
    for (final c in _cats) {
      if (c.name == name) return c;
    }
    return null;
  }

  void _open(Note n, {bool isNew = false}) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => NoteEditScreen(repo: widget.repo, note: n, isNew: isNew, categories: _cats)));
  }

  bool _match(Note n) {
    if (_category.isNotEmpty && n.category != _category) return false;
    if (_query.trim().isNotEmpty && !fold(n.searchText).contains(fold(_query.trim()))) return false;
    return true;
  }

  void _moveNote(String dragId, String targetId, List<Note> displayed) {
    final diff = reorderSlots<Note>(
      displayed: displayed,
      idOf: (n) => n.id,
      orderOf: (n) => n.order,
      dragId: dragId,
      targetId: targetId,
    );
    if (diff.isNotEmpty) widget.repo.setNoteOrders(diff);
  }

  void _moveCategory(String dragId, String targetId) {
    final diff = reorderSlots<Category>(
      displayed: _cats,
      idOf: (c) => c.id,
      orderOf: (c) => c.order,
      dragId: dragId,
      targetId: targetId,
    );
    if (diff.isNotEmpty) widget.repo.setCategoryOrders(diff);
  }

  List<Widget> _section(String? title, List<Note> list) {
    return [
      if (title != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Text(title, style: Theme.of(context).textTheme.labelLarge),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 280,
            mainAxisExtent: 206,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              final n = list[i];
              return LayoutBuilder(
                builder: (context, cons) => DragSlot(
                  group: 'note',
                  data: n.id,
                  width: cons.maxWidth,
                  height: 206,
                  scroller: _scroller,
                  onDrop: (d, t) => _moveNote(d, t, list),
                  child: PressScale(
                    scale: 0.97,
                    child: _NoteCard(
                      note: n,
                      cat: _catOf(n.category),
                      links: _linkCount[n.id] ?? 0,
                      onTap: () => _open(n),
                      onPin: () {
                        n.pinned = !n.pinned;
                        widget.repo.saveNote(n);
                      },
                    ),
                  ),
                ),
              );
            },
            childCount: list.length,
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const Icon(Icons.sticky_note_2_outlined),
          const SizedBox(width: 8),
          Flexible(
              child: Text(widget.spaceName.isEmpty ? 'Ghi chú' : 'Ghi chú · ${widget.spaceName}',
                  overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          PIconButton(
            tooltip: 'Danh sách chung',
            icon: Icon(widget.spaceName.isEmpty ? Icons.group_outlined : Icons.groups),
            onPressed: widget.onSpaces,
          ),
          PIconButton(
            tooltip: 'Thùng rác',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => TrashScreen(repo: widget.repo))),
          ),
        ],
      ),
      floatingActionButton: PFab(
        icon: const Icon(Icons.add),
        label: const Text('Ghi chú'),
        onPressed: () => _open(
            Note(
                id: widget.repo.newNoteId(),
                order: -DateTime.now().millisecondsSinceEpoch.toDouble(),
                category: _category),
            isNew: true),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Column(children: [
            TextField(
              controller: _search,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                prefixIcon: const Icon(Icons.search),
                hintText: 'Tìm ghi chú',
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
                      group: 'ncat',
                      data: c.id,
                      onDrop: _moveCategory,
                      child: PressScale(
                        child: ChoiceChip(
                          avatar: Icon(catIcon(c.icon), size: 16, color: catColorOf(c).fg),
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
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Giữ vào ghi chú rồi kéo để đổi vị trí',
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        Expanded(
          child: Container(
            key: _viewKey,
            child: StreamBuilder<List<Note>>(
              stream: widget.repo.watchNotes(),
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text('Lỗi tải ghi chú: ${snap.error}'));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                if (!_purged) {
                  _purged = true;
                  widget.repo.purgeTrash(snap.data!); // don ghi chu qua 30 ngay trong thung rac
                }
                final all = snap.data!.where((n) => !n.deleted).toList();
                if (all.isEmpty) {
                  return const Center(
                      child: Text('Chưa có ghi chú nào.\nBấm "Ghi chú" để tạo.',
                          textAlign: TextAlign.center));
                }
                final shown = all.where(_match).toList();
                if (shown.isEmpty) return const Center(child: Text('Không có ghi chú nào khớp.'));
                final pinned = shown.where((n) => n.pinned).toList();
                final others = shown.where((n) => !n.pinned).toList();
                return CustomScrollView(controller: _scroll, slivers: [
                  if (pinned.isNotEmpty) ..._section('Đã ghim', pinned),
                  if (others.isNotEmpty) ..._section(pinned.isEmpty ? null : 'Khác', others),
                  const SliverToBoxAdapter(child: SizedBox(height: 88)),
                ]);
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final Note note;
  final Category? cat;
  final int links;
  final VoidCallback onTap, onPin;

  const _NoteCard({
    required this.note,
    required this.cat,
    required this.links,
    required this.onTap,
    required this.onPin,
  });

  @override
  Widget build(BuildContext context) {
    final t = noteThemeOf(context, legacy: note.color, colorValue: note.colorValue);
    final items = note.items.where((i) => i.text.trim().isNotEmpty).toList();
    final hasTitle = note.title.trim().isNotEmpty;
    return Material(
      color: t.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: kRed, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 2),
          child: DefaultTextStyle(
            style: TextStyle(color: t.ink, fontSize: 13, height: 1.35),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(
                    hasTitle
                        ? note.title.trim()
                        : (note.content.trim().isEmpty && items.isEmpty ? '(ghi chú trống)' : ''),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
                if (note.pinned) Icon(Icons.push_pin, size: 16, color: t.ink),
              ]),
              Expanded(
                child: ClipRect(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (note.content.trim().isNotEmpty)
                      Text(note.content.trim(),
                          maxLines: items.isEmpty ? 5 : 2, overflow: TextOverflow.ellipsis),
                    for (final i in items.take(3))
                      Row(children: [
                        Icon(i.done ? Icons.check_box : Icons.check_box_outline_blank,
                            size: 15, color: t.ink),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(i.text.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  decoration: i.done ? TextDecoration.lineThrough : null,
                                  color: i.done ? t.ink.withValues(alpha: 0.6) : t.ink)),
                        ),
                      ]),
                    if (items.length > 3)
                      Text('+${items.length - 3} mục khác', style: const TextStyle(fontSize: 11)),
                  ]),
                ),
              ),
              if (links > 0 || cat != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: [
                    if (links > 0) ...[
                      Icon(Icons.alarm, size: 13, color: t.ink),
                      const SizedBox(width: 2),
                      Text('$links nhắc việc', style: const TextStyle(fontSize: 11)),
                      const SizedBox(width: 8),
                    ],
                    if (cat != null)
                      Expanded(
                          child: Text(cat!.name,
                              overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))),
                  ]),
                ),
              Row(children: [
                const Spacer(),
                PIconButton(
                  tooltip: note.pinned ? 'Bỏ ghim' : 'Ghim',
                  onPressed: onPin,
                  icon: Icon(note.pinned ? Icons.push_pin : Icons.push_pin_outlined, color: t.ink),
                  iconSize: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
                  visualDensity: VisualDensity.compact,
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ======================= Thung rac =======================
class TrashScreen extends StatelessWidget {
  final Repo repo;
  const TrashScreen({super.key, required this.repo});

  Future<bool> _confirm(BuildContext context, String title, String body, String ok) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Note>>(
      stream: repo.watchNotes(),
      builder: (context, snap) {
        final trash = (snap.data ?? const <Note>[]).where((n) => n.deleted).toList()
          ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
        return Scaffold(
          appBar: AppBar(
            title: const Text('Thùng rác'),
            actions: [
              if (trash.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).appBarTheme.foregroundColor),
                  onPressed: () async {
                    if (await _confirm(context, 'Dọn sạch thùng rác?',
                        'Tất cả ghi chú trong thùng rác sẽ bị xóa vĩnh viễn.', 'Xóa hết')) {
                      await repo.purgeTrash(trash, all: true);
                    }
                  },
                  child: const Text('Dọn sạch'),
                ),
            ],
          ),
          body: !snap.hasData
              ? const Center(child: CircularProgressIndicator())
              : trash.isEmpty
                  ? const Center(
                      child: Text('Thùng rác trống.\nGhi chú đã xóa được giữ 30 ngày.',
                          textAlign: TextAlign.center))
                  : ListView(padding: const EdgeInsets.all(10), children: [
                      for (final n in trash)
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: kRed, width: 1.5)),
                          child: ListTile(
                            title: Text(n.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(n.deletedAt > 0
                                ? 'Đã xóa ${DateFormat('dd-MM-yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(n.deletedAt))}'
                                : 'Đã xóa'),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              PIconButton(
                                  tooltip: 'Khôi phục',
                                  icon: const Icon(Icons.restore),
                                  onPressed: () => repo.restoreNote(n)),
                              PIconButton(
                                  tooltip: 'Xóa vĩnh viễn',
                                  icon: const Icon(Icons.delete_forever_outlined),
                                  onPressed: () async {
                                    if (await _confirm(context, 'Xóa vĩnh viễn?',
                                        'Ghi chú này sẽ không khôi phục được nữa.', 'Xóa')) {
                                      await repo.deleteNoteForever(n);
                                    }
                                  }),
                            ]),
                          ),
                        ),
                    ]),
        );
      },
    );
  }
}
