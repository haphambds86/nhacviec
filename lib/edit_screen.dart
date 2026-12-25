import 'dart:async';

import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'catalog.dart';
import 'press.dart';
import 'package:intl/intl.dart';

import 'alarm_service.dart';
import 'drag_utils.dart';
import 'lunar.dart';
import 'models.dart';
import 'note_edit_screen.dart';
import 'recurrence.dart';
import 'repo.dart';
import 'ringtones.dart';

class EditScreen extends StatefulWidget {
  final Repo repo;
  final Reminder reminder;
  final bool isNew;
  final List<Category> categories;
  const EditScreen(
      {super.key,
      required this.repo,
      required this.reminder,
      required this.isNew,
      this.categories = const []});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late List<Schedule> _schedules;
  late bool _enabled;
  late String _ringtone;
  late bool _speak;
  late String _category;
  late String _voice;
  late String _rate;
  late String _noteId;
  List<Note> _notes = [];
  StreamSubscription<List<Note>>? _noteSub;
  List<VoiceInfo> _voices = [];
  final AudioPlayer _player = AudioPlayer();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _viewKey = GlobalKey();
  late final AutoScroller _scroller = AutoScroller(_scroll, _viewKey);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final r = widget.reminder;
    _title = TextEditingController(text: r.title);
    _note = TextEditingController(text: r.note);
    _enabled = r.enabled;
    _ringtone = r.ringtone;
    _speak = r.speak;
    _category = r.category;
    _voice = r.voice;
    _rate = r.rate;
    _noteId = r.noteId;
    _noteSub = widget.repo.watchNotes().listen((l) {
      if (mounted) setState(() => _notes = l.where((n) => !n.deleted).toList());
    });
    if (canPickRingtoneFile) {
      listVoices().then((v) {
        if (mounted) setState(() => _voices = v);
      });
    }
    _schedules = r.schedules.map((s) => s.copy()).toList();
    if (widget.isNew && _schedules.isEmpty) _addSchedule();
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _player.dispose();
    _scroll.dispose();
    _noteSub?.cancel();
    super.dispose();
  }

  void _addSchedule() {
    final t = DateTime.now().add(const Duration(hours: 1));
    _schedules.add(Schedule(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      date: DateFormat('yyyy-MM-dd').format(t),
      time: DateFormat('HH:mm').format(t),
    ));
  }

  /// Giu nguyen vi tri cuon sau khi chon ngay/gio (tranh bi nhay len dau trang).
  void _keepScroll(double offset) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
      }
    });
  }

  Future<void> _pickDate(Schedule s) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final keep = _scroll.hasClients ? _scroll.offset : 0.0;
    final cur = DateTime.parse(s.date);
    final d = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() {
        s.date = DateFormat('yyyy-MM-dd').format(d);
        s.doneDate = null;
        if (s.calendar == 'lunar' && s.repeat != 'none') _syncLunar(s);
      });
    }
    _keepScroll(keep);
  }

  Future<void> _pickTime(Schedule s) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final keep = _scroll.hasClients ? _scroll.offset : 0.0;
    final p = s.time.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) {
      setState(() => s.time =
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
    }
    _keepScroll(keep);
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      _msg('Hãy nhập nội dung nhắc việc');
      return;
    }
    setState(() => _saving = true);
    for (final s in _schedules) {
      if (s.repeat == 'weekly' && s.weekdays.isEmpty) {
        s.weekdays = [DateTime.parse(s.date).weekday];
      }
      if (s.repeat != 'weekly') s.weekdays = [];
    }
    final r = widget.reminder
      ..title = _title.text.trim()
      ..note = _note.text
      ..category = _category
      ..enabled = _enabled
      ..ringtone = _ringtone
      ..speak = _speak
      ..voice = _voice
      ..rate = _rate
      ..noteId = _noteId
      ..schedules = _schedules;
    try {
      // Khong cho doi qua lau khi offline: ghi vao bo nho tam, tu dong dong bo khi co mang.
      widget.repo.save(r);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg('Lỗi lưu: $e');
      }
    }
  }

  Note? get _linked {
    for (final n in _notes) {
      if (n.id == _noteId) return n;
    }
    return null;
  }

  void _openNote(Note n, {bool isNew = false}) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => NoteEditScreen(
              repo: widget.repo, note: n, isNew: isNew, categories: widget.categories)));

  Future<void> _pickNote() async {
    final picked = await showDialog<Note>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Chọn ghi chú'),
        children: [
          if (_notes.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('Chưa có ghi chú nào.')),
          for (final n in _notes)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, n),
              child: Row(children: [
                const Icon(Icons.sticky_note_2_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(n.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
      ),
    );
    if (picked != null) setState(() => _noteId = picked.id);
  }

  void _newNote() {
    final title = _title.text.trim();
    final n = Note(
      id: widget.repo.newNoteId(),
      title: title,
      order: -DateTime.now().millisecondsSinceEpoch.toDouble(),
      category: _category,
    );
    widget.repo.saveNote(n);
    setState(() => _noteId = n.id);
    _openNote(n);
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _preview() async {
    await _player.stop();
    if (_ringtone == 'vibrate') {
      HapticFeedback.heavyImpact();
      _msg('Chế độ chỉ rung: chuông sẽ rung, không phát nhạc.');
      return;
    }
    if (_ringtone == 'default') {
      _msg('Âm mặc định của máy chỉ nghe được khi chuông reo trên điện thoại.');
      return;
    }
    try {
      if (_ringtone.startsWith('file:')) {
        await _player.play(DeviceFileSource(_ringtone.substring(5)));
      } else {
        await _player.play(AssetSource('ringtones/$_ringtone.wav'));
      }
    } catch (e) {
      _msg('Không phát được nhạc: $e');
    }
  }

  Future<void> _pickFile() async {
    try {
      final p = await pickRingtoneFile();
      if (p != null) setState(() => _ringtone = p);
    } catch (e) {
      _msg('Không chọn được file: $e');
    }
  }

  List<DropdownMenuItem<String>> _ringtoneItems() {
    final items = [
      for (final r in kRingtones) DropdownMenuItem(value: r.id, child: Text(r.name)),
    ];
    if (_ringtone.startsWith('file:')) {
      final name = _ringtone.split(RegExp(r'[\\/]')).last.replaceFirst('ringtone_', '');
      items.add(DropdownMenuItem(value: _ringtone, child: Text('Nhạc trong máy: $name')));
    }
    return items;
  }

  Widget _pill(IconData ic, String text, VoidCallback onTap) => PressScale(child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 42),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 16),
            const SizedBox(width: 4),
            Text(text),
          ]),
        ),
      ));

  void _moveSchedule(String dragId, String targetId) {
    final from = _schedules.indexWhere((e) => e.id == dragId);
    final to = _schedules.indexWhere((e) => e.id == targetId);
    if (from < 0 || to < 0 || from == to) return;
    setState(() {
      final item = _schedules.removeAt(from);
      _schedules.insert(to, item);
    });
  }

  void _syncLunar(Schedule s) {
    final l = solarToLunar(DateTime.parse(s.date));
    s.lday = l.day;
    s.lmonth = l.month;
    s.lleap = l.leap;
  }

  void _preset(Schedule s, String rep, int day, [int month = 1]) => setState(() {
        s.calendar = 'lunar';
        s.repeat = rep;
        s.lday = day;
        s.lmonth = month;
        s.lleap = false;
        s.doneDate = null;
      });

  final Set<String> _showDays = {};

  Widget _scheduleCard(Schedule s) {
    final lunar = s.calendar == 'lunar';
    final repeatKeys = lunar ? ['none', 'monthly', 'yearly'] : kRepeatNames.keys.toList();
    final repValue = repeatKeys.contains(s.repeat) ? s.repeat : repeatKeys.first;
    return Card(
      key: ValueKey(s.id),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kRed, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              flex: 5,
              child: _pill(Icons.calendar_month, s.repeat == 'none' ? s.displayDate : 'Từ ${s.displayDate}',
                  () => _pickDate(s)),
            ),
            const SizedBox(width: 6),
            Expanded(flex: 3, child: _pill(Icons.access_time, s.time, () => _pickTime(s))),
            Switch(
              value: s.enabled,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: (v) => setState(() => s.enabled = v),
            ),
            PIconButton(
              tooltip: 'Xóa lần nhắc này',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: const Icon(Icons.close, size: 20),
              onPressed: () => setState(() => _schedules.remove(s)),
            ),
          ]),
          DragHandle(
            group: 'sch',
            data: s.id,
            scroller: _scroller,
            feedback: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF534AB7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('Giờ nhắc ${s.time}', style: const TextStyle(color: Colors.white)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Row(children: [
                const Icon(Icons.drag_indicator, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(lunarLabel(DateTime.parse(s.date)),
                      style: Theme.of(context).textTheme.bodySmall),
                ),
              ]),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'solar', label: Text('Dương lịch')),
                ButtonSegment(value: 'lunar', label: Text('Âm lịch')),
              ],
              selected: {s.calendar},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() {
                s.calendar = v.first;
                s.doneDate = null;
                if (s.calendar == 'lunar') {
                  if (!['none', 'monthly', 'yearly'].contains(s.repeat)) s.repeat = 'yearly';
                  if (s.repeat != 'none') _syncLunar(s);
                }
              }),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: repValue,
            decoration: const InputDecoration(
                labelText: 'Lặp lại', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final k in repeatKeys)
                DropdownMenuItem(
                    value: k,
                    child: Text(lunar && k != 'none' ? '${kRepeatNames[k]} (âm lịch)' : kRepeatNames[k]!)),
            ],
            onChanged: (v) => setState(() {
              s.repeat = v ?? 'none';
              s.doneDate = null;
              if (s.repeat == 'weekly' && s.weekdays.isEmpty) {
                s.weekdays = [DateTime.parse(s.date).weekday];
              }
              if (lunar && s.repeat != 'none') _syncLunar(s);
            }),
          ),
          if (s.repeat == 'weekly' && !lunar) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Expanded(
                  child: Text(
                    s.weekdays.isEmpty
                        ? 'Chưa chọn thứ nào'
                        : 'Các thứ: ${(List<int>.of(s.weekdays)..sort()).map((d) => kWeekdayNames[d - 1]).join(', ')}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    if (!_showDays.remove(s.id)) _showDays.add(s.id);
                  }),
                  icon: Icon(_showDays.contains(s.id) ? Icons.expand_less : Icons.expand_more),
                  label: Text(_showDays.contains(s.id) ? 'Ẩn bảng thứ' : 'Chọn thứ'),
                ),
              ]),
            ),
            if (_showDays.contains(s.id))
              Wrap(spacing: 6, children: [
                for (var d = 1; d <= 7; d++)
                  PressScale(child: FilterChip(
                    label: Text(kWeekdayNames[d - 1]),
                    selected: s.weekdays.contains(d),
                    onSelected: (on) => setState(() {
                      if (on) {
                        s.weekdays.add(d);
                      } else {
                        s.weekdays.remove(d);
                      }
                    }),
                  )),
              ]),
          ],
          if (lunar) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              PressScale(child: ActionChip(label: const Text('Mùng 1 hằng tháng'), onPressed: () => _preset(s, 'monthly', 1))),
              PressScale(child: ActionChip(label: const Text('Rằm hằng tháng'), onPressed: () => _preset(s, 'monthly', 15))),
              PressScale(child: ActionChip(label: const Text('Mùng 1 Tết'), onPressed: () => _preset(s, 'yearly', 1, 1))),
              PressScale(child: ActionChip(label: const Text('Rằm Trung thu'), onPressed: () => _preset(s, 'yearly', 15, 8))),
              PressScale(child: ActionChip(
                label: const Text('Hằng năm theo ngày đã chọn (giỗ)'),
                onPressed: () => setState(() {
                  s.repeat = 'yearly';
                  s.doneDate = null;
                  _syncLunar(s);
                }),
              )),
            ]),
            if (s.repeat != 'none') ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    value: s.lday < 1 || s.lday > 30 ? 1 : s.lday,
                    decoration: const InputDecoration(
                        labelText: 'Ngày âm lịch', border: OutlineInputBorder(), isDense: true),
                    items: [
                      for (var d = 1; d <= 30; d++) DropdownMenuItem(value: d, child: Text('Ngày $d')),
                    ],
                    onChanged: (v) => setState(() => s.lday = v ?? 1),
                  ),
                ),
                if (s.repeat == 'yearly') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      isExpanded: true,
                      value: s.lmonth < 1 || s.lmonth > 12 ? 1 : s.lmonth,
                      decoration: const InputDecoration(
                          labelText: 'Tháng âm lịch', border: OutlineInputBorder(), isDense: true),
                      items: [
                        for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text('Tháng $m')),
                      ],
                      onChanged: (v) => setState(() => s.lmonth = v ?? 1),
                    ),
                  ),
                ],
              ]),
              if (s.repeat == 'yearly')
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tháng nhuận'),
                  subtitle: const Text('Chỉ nhắc ở năm có tháng nhuận này'),
                  value: s.lleap,
                  onChanged: (v) => setState(() => s.lleap = v),
                ),
              if (s.lday == 30)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Tháng thiếu (29 ngày) sẽ nhắc vào ngày cuối tháng.',
                      style: TextStyle(fontSize: 12)),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Nút "Từ ..." phía trên là ngày bắt đầu tính (dương lịch).',
                    style: TextStyle(fontSize: 12)),
              ),
            ],
          ],
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            isExpanded: true,
            value: kLeadOptions.contains(s.lead) ? s.lead : 0,
            decoration: const InputDecoration(
                labelText: 'Nhắc trước', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final m in kLeadOptions) DropdownMenuItem(value: m, child: Text(leadLabel(m))),
            ],
            onChanged: (v) => setState(() => s.lead = v ?? 0),
          ),
        ]),
      ),
    );
  }

  /// Cai dat doc noi dung cho tung gio nhac (nam trong muc "Doc noi dung bang giong doc").
  Widget _speechBlock(Schedule s) {
    final title = s.repeat == 'none' ? s.displayDate : repeatLabel(s);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.alarm, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Giờ nhắc: $title  ${s.time}',
                style: Theme.of(context).textTheme.labelLarge, overflow: TextOverflow.ellipsis),
          ),
        ]),
        const SizedBox(height: 8),
        TextFormField(
          key: ValueKey('sc_${s.id}'),
          initialValue: '${s.speakCount}',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          decoration: const InputDecoration(
              labelText: 'Số lần đọc (0 = đọc đến khi tắt chuông)',
              border: OutlineInputBorder(),
              isDense: true),
          onChanged: (v) => s.speakCount = int.tryParse(v) ?? 0,
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<int>(
              isExpanded: true,
              value: kGapOptions.contains(s.speakGap) ? s.speakGap : 2,
              decoration: const InputDecoration(
                  labelText: 'Cách nhau', border: OutlineInputBorder(), isDense: true),
              items: [for (final g in kGapOptions) DropdownMenuItem(value: g, child: Text(gapLabel(g)))],
              onChanged: (v) => setState(() => s.speakGap = v ?? 2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              value: kRateNames.containsKey(s.rate) ? s.rate : 'normal',
              decoration: const InputDecoration(
                  labelText: 'Tốc độ đọc', border: OutlineInputBorder(), isDense: true),
              items: [
                for (final e in kRateNames.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => s.rate = v ?? 'normal'),
            ),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = [
      for (final c in widget.categories) c.name,
      if (_category.isNotEmpty && !widget.categories.any((c) => c.name == _category)) _category,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Thêm nhắc việc' : 'Sửa nhắc việc'),
      ),
      floatingActionButton: PFab(
        icon: const Icon(Icons.check),
        label: const Text('Lưu'),
        onPressed: _saving ? () {} : _save,
      ),
      body: Container(
        key: _viewKey,
        child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(
                labelText: 'Nội dung nhắc việc', border: OutlineInputBorder()),
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
                labelText: 'Ghi chú dài (không bắt buộc)',
                alignLabelWithHint: true,
                border: OutlineInputBorder()),
            minLines: 4,
            maxLines: 12,
            keyboardType: TextInputType.multiline,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: _category,
            decoration: const InputDecoration(labelText: 'Nhóm', border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem(value: '', child: Text('Không phân loại')),
              for (final c in cats) DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => setState(() => _category = v ?? ''),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bật nhắc việc này'),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          const Divider(),
          Text('Các lần nhắc', style: Theme.of(context).textTheme.titleMedium),
          if (_schedules.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('Giữ vào dòng có biểu tượng ⠿ rồi kéo để đổi vị trí giờ nhắc',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 8),
          for (final s in _schedules)
            DropSlot(
              key: ValueKey('drop_${s.id}'),
              group: 'sch',
              data: s.id,
              onDrop: _moveSchedule,
              child: _scheduleCard(s),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: PressScale(child: TextButton.icon(
              icon: const Icon(Icons.add_alarm),
              label: const Text('Thêm giờ nhắc'),
              onPressed: () => setState(_addSchedule),
            )),
          ),
          const Divider(),
          Text('Ghi chú liên kết', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_linked != null)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE24B4A), width: 1.5)),
              child: ListTile(
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(_linked!.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_linked!.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => _openNote(_linked!),
                trailing: PIconButton(
                    tooltip: 'Bỏ liên kết',
                    icon: const Icon(Icons.link_off),
                    onPressed: () => setState(() => _noteId = '')),
              ),
            )
          else
            Row(children: [
              Expanded(
                child: PressScale(child: OutlinedButton.icon(
                    onPressed: _pickNote,
                    icon: const Icon(Icons.link),
                    label: const Text('Chọn ghi chú'))),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PressScale(child: OutlinedButton.icon(
                    onPressed: _newNote,
                    icon: const Icon(Icons.note_add_outlined),
                    label: const Text('Tạo ghi chú mới'))),
              ),
            ]),
          const SizedBox(height: 8),
          const Divider(),
          Text('Âm thanh', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                value: _ringtoneItems().any((e) => e.value == _ringtone) ? _ringtone : 'default',
                decoration:
                    const InputDecoration(labelText: 'Nhạc chuông', border: OutlineInputBorder()),
                items: _ringtoneItems(),
                onChanged: (v) => setState(() => _ringtone = v ?? 'default'),
              ),
            ),
            PIconButton(tooltip: 'Nghe thử', icon: const Icon(Icons.play_circle), onPressed: _preview),
          ]),
          if (canPickRingtoneFile)
            Align(
              alignment: Alignment.centerLeft,
              child: PressScale(child: TextButton.icon(
                icon: const Icon(Icons.folder_open),
                label: const Text('Chọn nhạc trong máy'),
                onPressed: _pickFile,
              )),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Đọc nội dung bằng giọng đọc'),
            subtitle: const Text('Chỉ đọc nội dung nhắc việc khi chuông reo (tiếng Việt)'),
            value: _speak,
            onChanged: (v) => setState(() => _speak = v),
          ),
          if (_speak) ...[
            if (canPickRingtoneFile)
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: (_voice.isEmpty || _voices.any((v) => v.id == _voice)) ? _voice : '__missing',
                decoration: const InputDecoration(labelText: 'Giọng đọc trong máy'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Mặc định của máy')),
                  for (final v in _voices) DropdownMenuItem(value: v.id, child: Text(v.label)),
                  if (_voice.isNotEmpty && !_voices.any((v) => v.id == _voice))
                    const DropdownMenuItem(
                        value: '__missing', child: Text('Giọng đã chọn (máy này không có)')),
                ],
                onChanged: (v) => setState(() => _voice = (v == null || v == '__missing') ? '' : v),
              ),
            if (canPickRingtoneFile && _voices.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                    'Máy chưa báo giọng tiếng Việt riêng nên sẽ dùng giọng mặc định. Bạn có thể tải thêm trong Cài đặt máy, mục Chuyển văn bản thành giọng nói.',
                    style: TextStyle(fontSize: 12)),
              ),
            if (canPickRingtoneFile)
              Align(
                alignment: Alignment.centerLeft,
                child: PressScale(child: TextButton.icon(
                  icon: const Icon(Icons.record_voice_over),
                  label: const Text('Nghe thử giọng đọc'),
                  onPressed: () => previewVoice(
                      _title.text.trim().isEmpty ? 'Đây là giọng đọc thử' : _title.text.trim(),
                      _voice,
                      _schedules.isEmpty ? 'normal' : _schedules.first.rate),
                )),
              ),
            for (final s in _schedules) _speechBlock(s),
          ],
        ],
      ),
      ),
    );
  }
}
