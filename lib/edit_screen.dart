import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'alarm_service.dart';
import 'models.dart';
import 'repo.dart';
import 'ringtones.dart';

class EditScreen extends StatefulWidget {
  final Repo repo;
  final Reminder reminder;
  final bool isNew;
  const EditScreen({super.key, required this.repo, required this.reminder, required this.isNew});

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
  final AudioPlayer _player = AudioPlayer();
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
    _schedules = r.schedules
        .map((s) => Schedule(id: s.id, date: s.date, time: s.time, enabled: s.enabled))
        .toList();
    if (widget.isNew && _schedules.isEmpty) _addSchedule();
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _player.dispose();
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

  Future<void> _pickDate(Schedule s) async {
    final cur = DateTime.parse(s.date);
    final d = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => s.date = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _pickTime(Schedule s) async {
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
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Hãy nhập nội dung nhắc việc')));
      return;
    }
    setState(() => _saving = true);
    final r = widget.reminder
      ..title = _title.text.trim()
      ..note = _note.text
      ..enabled = _enabled
      ..ringtone = _ringtone
      ..speak = _speak
      ..schedules = _schedules;
    try {
      // Khong cho doi qua lau khi offline: ghi vao bo nho tam, tu dong dong bo khi co mang.
      widget.repo.save(r);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi lưu: $e')));
      }
    }
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _preview() async {
    await _player.stop();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Thêm nhắc việc' : 'Sửa nhắc việc'),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: const Text('Lưu'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bật nhắc việc này'),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          const Divider(),
          Text('Các lần nhắc', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final s in _schedules)
            Card(
              key: ValueKey(s.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(children: [
                  Expanded(
                    child: Wrap(spacing: 8, children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_month),
                        label: Text(s.displayDate),
                        onPressed: () => _pickDate(s),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.access_time),
                        label: Text(s.time),
                        onPressed: () => _pickTime(s),
                      ),
                    ]),
                  ),
                  Switch(value: s.enabled, onChanged: (v) => setState(() => s.enabled = v)),
                  IconButton(
                    tooltip: 'Xóa lần nhắc này',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _schedules.remove(s)),
                  ),
                ]),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add_alarm),
              label: const Text('Thêm giờ nhắc'),
              onPressed: () => setState(_addSchedule),
            ),
          ),
          const Divider(),
          Text('Âm thanh', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                value: _ringtoneItems().any((e) => e.value == _ringtone) ? _ringtone : 'default',
                decoration: const InputDecoration(labelText: 'Nhạc chuông', border: OutlineInputBorder()),
                items: _ringtoneItems(),
                onChanged: (v) => setState(() => _ringtone = v ?? 'default'),
              ),
            ),
            IconButton(tooltip: 'Nghe thử', icon: const Icon(Icons.play_circle), onPressed: _preview),
          ]),
          if (canPickRingtoneFile)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.folder_open),
                label: const Text('Chọn nhạc trong máy'),
                onPressed: _pickFile,
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Đọc nội dung bằng giọng chị Google'),
            subtitle: const Text('Đọc khi chuông reo (tiếng Việt)'),
            value: _speak,
            onChanged: (v) => setState(() => _speak = v),
          ),
        ],
      ),
    );
  }
}
