import 'dart:async';

import 'package:flutter/material.dart';
import 'press.dart';
import 'package:intl/intl.dart';

import 'catalog.dart';
import 'edit_screen.dart';
import 'models.dart';
import 'recurrence.dart';
import 'repo.dart';

class NoteEditScreen extends StatefulWidget {
  final Repo repo;
  final Note note;
  final bool isNew;
  final List<Category> categories;
  const NoteEditScreen(
      {super.key,
      required this.repo,
      required this.note,
      required this.isNew,
      this.categories = const []});

  @override
  State<NoteEditScreen> createState() => _NoteEditScreenState();
}

class _NoteEditScreenState extends State<NoteEditScreen> {
  late final TextEditingController _title;
  late final TextEditingController _content;
  late List<NoteItem> _items;
  final Map<String, TextEditingController> _ictl = {};
  late int _color;
  late int _colorValue;
  late bool _pinned;
  late String _category;
  Timer? _timer;
  bool _dirty = false;
  late bool _persisted;
  String _status = '';

  @override
  void initState() {
    super.initState();
    final n = widget.note;
    _title = TextEditingController(text: n.title);
    _content = TextEditingController(text: n.content);
    _items = n.items.map((i) => NoteItem(id: i.id, text: i.text, done: i.done)).toList();
    for (final i in _items) {
      _ictl[i.id] = TextEditingController(text: i.text);
    }
    _color = n.color;
    _colorValue = n.colorValue;
    _pinned = n.pinned;
    _category = n.category;
    _persisted = !widget.isNew;
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_dirty) _save(notify: false);
    _title.dispose();
    _content.dispose();
    for (final c in _ictl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Note _collect() {
    final n = widget.note;
    n.title = _title.text;
    n.content = _content.text;
    n.items = [for (final i in _items) NoteItem(id: i.id, text: _ictl[i.id]?.text ?? i.text, done: i.done)];
    n.color = _color;
    n.colorValue = _colorValue;
    n.pinned = _pinned;
    n.category = _category;
    return n;
  }

  void _changed() {
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 800), _save);
  }

  void _save({bool force = false, bool notify = true}) {
    _timer?.cancel();
    final n = _collect();
    if (!force && !_persisted && n.isEmpty) return;
    widget.repo.saveNote(n);
    _persisted = true;
    _dirty = false;
    if (notify && mounted) setState(() => _status = 'Đã tự lưu');
  }

  void _addItem() {
    final it = NoteItem(id: DateTime.now().microsecondsSinceEpoch.toString());
    _ictl[it.id] = TextEditingController();
    setState(() => _items.add(it));
    _changed();
  }

  void _removeItem(NoteItem it) {
    setState(() => _items.remove(it));
    _ictl.remove(it.id)?.dispose();
    _changed();
  }

  Future<void> _trash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Chuyển vào thùng rác?'),
        content: const Text(
            'Ghi chú được giữ 30 ngày trong thùng rác. Các nhắc việc gắn với ghi chú vẫn còn, chỉ không hiện nội dung ghi chú nữa.'),
        actions: [
          PressScale(child: TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy'))),
          PressScale(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chuyển'))),
        ],
      ),
    );
    if (ok != true) return;
    _timer?.cancel();
    _dirty = false;
    if (_persisted) widget.repo.trashNote(widget.note);
    if (mounted) Navigator.pop(context);
  }

  void _createReminder() {
    _save(force: true);
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => EditScreen(
                repo: widget.repo,
                categories: widget.categories,
                isNew: true,
                reminder: Reminder(
                  id: widget.repo.newId(),
                  order: DateTime.now().millisecondsSinceEpoch.toDouble(),
                  title: _title.text.trim().isEmpty ? widget.note.displayTitle : _title.text.trim(),
                  category: _category,
                  noteId: widget.note.id,
                ))));
  }

  Future<void> _attachExisting() async {
    _save(force: true);
    final list = await widget.repo.getAll();
    if (!mounted) return;
    final picked = await showDialog<Reminder>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Gắn vào nhắc việc nào?'),
        children: [
          if (list.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('Chưa có nhắc việc nào.')),
          for (final r in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, r),
              child: Row(children: [
                const Icon(Icons.alarm, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(r.title.isEmpty ? '(không có tiêu đề)' : r.title)),
                if (r.noteId.isNotEmpty && r.noteId != widget.note.id)
                  const Text('đang gắn ghi chú khác', style: TextStyle(fontSize: 11)),
              ]),
            ),
        ],
      ),
    );
    if (picked != null) widget.repo.setReminderNote(picked, widget.note.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = noteThemeOf(context, legacy: _color, colorValue: _colorValue);
    final cats = [
      for (final c in widget.categories) c.name,
      if (_category.isNotEmpty && !widget.categories.any((c) => c.name == _category)) _category,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_status.isEmpty ? (widget.isNew ? 'Ghi chú mới' : 'Ghi chú') : _status,
            style: const TextStyle(fontSize: 16)),
        actions: [
          PIconButton(
            tooltip: _pinned ? 'Bỏ ghim' : 'Ghim',
            icon: Icon(_pinned ? Icons.push_pin : Icons.push_pin_outlined),
            onPressed: () {
              setState(() => _pinned = !_pinned);
              _changed();
            },
          ),
          PIconButton(
            tooltip: 'Chuyển vào thùng rác',
            icon: const Icon(Icons.delete_outline),
            onPressed: _trash,
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kRed, width: 1.5),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              textSelectionTheme: TextSelectionThemeData(cursorColor: t.ink),
            ),
            child: DefaultTextStyle(
              style: TextStyle(color: t.ink, fontSize: 15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(
                  controller: _title,
                  style: TextStyle(color: t.ink, fontSize: 20, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                      hintText: 'Tiêu đề',
                      hintStyle: TextStyle(color: t.ink.withValues(alpha: 0.5)),
                      border: InputBorder.none),
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => _changed(),
                ),
                TextField(
                  controller: _content,
                  style: TextStyle(color: t.ink, fontSize: 16, height: 1.5),
                  decoration: InputDecoration(
                      hintText: 'Nội dung ghi chú',
                      hintStyle: TextStyle(color: t.ink.withValues(alpha: 0.5)),
                      border: InputBorder.none),
                  minLines: 5,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  onChanged: (_) => _changed(),
                ),
                for (final it in _items)
                  Row(key: ValueKey(it.id), children: [
                    Checkbox(
                      value: it.done,
                      side: BorderSide(color: t.ink),
                      onChanged: (v) {
                        setState(() => it.done = v ?? false);
                        _changed();
                      },
                    ),
                    Expanded(
                      child: TextField(
                        controller: _ictl[it.id],
                        style: TextStyle(
                            color: t.ink.withValues(alpha: it.done ? 0.6 : 1),
                            decoration: it.done ? TextDecoration.lineThrough : null),
                        decoration: const InputDecoration(
                            isDense: true, border: InputBorder.none, hintText: 'Mục cần làm'),
                        onChanged: (_) => _changed(),
                      ),
                    ),
                    PIconButton(
                        tooltip: 'Xóa mục',
                        icon: Icon(Icons.close, size: 18, color: t.ink),
                        onPressed: () => _removeItem(it)),
                  ]),
                PressScale(child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: t.ink),
                  onPressed: _addItem,
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm mục (danh sách tick)'),
                )),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<Palette>(
          stream: widget.repo.watchPalette(),
          builder: (context, snap) {
            final pal = snap.data ?? defaultPalette();
            final colors = [...pal.colors, if (_colorValue != 0 && !pal.colors.contains(_colorValue)) _colorValue];
            Widget dot(Color fill, bool selected, VoidCallback onTap) => GestureDetector(
                  onTap: onTap,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                      border: Border.all(color: selected ? kPurple : Colors.grey, width: selected ? 3 : 1),
                    ),
                    child: selected ? const Icon(Icons.check, size: 16, color: kPurple) : null,
                  ),
                );
            return Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Màu:'),
              dot(noteTheme(context, 0).bg, _colorValue == 0 && _color == 0, () {
                setState(() {
                  _color = 0;
                  _colorValue = 0;
                });
                _changed();
              }),
              for (final c in colors)
                dot(noteThemeOf(context, colorValue: c).bg, _colorValue == c, () {
                  setState(() {
                    _color = 0;
                    _colorValue = c;
                  });
                  _changed();
                }),
            ]);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: _category,
          decoration: const InputDecoration(labelText: 'Nhóm'),
          items: [
            const DropdownMenuItem(value: '', child: Text('Không phân loại')),
            for (final c in cats) DropdownMenuItem(value: c, child: Text(c)),
          ],
          onChanged: (v) {
            setState(() => _category = v ?? '');
            _changed();
          },
        ),
        const SizedBox(height: 16),
        Text('Nhắc việc liên quan', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        StreamBuilder<List<Reminder>>(
          stream: widget.repo.watch(),
          builder: (context, snap) {
            final linked = (snap.data ?? const <Reminder>[]).where((r) => r.noteId == widget.note.id).toList();
            final now = DateTime.now();
            return Column(children: [
              if (linked.isEmpty)
                const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Chưa có nhắc việc nào gắn với ghi chú này.')),
              for (final r in linked)
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: kRed, width: 1.5)),
                  child: ListTile(
                    leading: const Icon(Icons.alarm, color: kPurple),
                    title: Text(r.title.isEmpty ? '(không có tiêu đề)' : r.title),
                    subtitle: Text(() {
                      final n = nextOfReminder(r, now);
                      return n == null ? 'Không còn lần nhắc sắp tới' : 'Tiếp theo: ${DateFormat('dd-MM-yyyy HH:mm').format(n)}';
                    }()),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => EditScreen(
                                repo: widget.repo,
                                categories: widget.categories,
                                reminder: r,
                                isNew: false))),
                    trailing: PIconButton(
                        tooltip: 'Bỏ liên kết',
                        icon: const Icon(Icons.link_off),
                        onPressed: () => widget.repo.setReminderNote(r, '')),
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: PressScale(child: OutlinedButton.icon(
                onPressed: _createReminder,
                icon: const Icon(Icons.alarm_add),
                label: const Text('Tạo nhắc việc'))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PressScale(child: OutlinedButton.icon(
                onPressed: _attachExisting,
                icon: const Icon(Icons.link),
                label: const Text('Gắn có sẵn'))),
          ),
        ]),
        const SizedBox(height: 24),
      ]),
    );
  }
}
