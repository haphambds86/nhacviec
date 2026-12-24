import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'press.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'models.dart';
import 'recurrence.dart';
import 'repo.dart';
import 'ringtones.dart';
import 'voice_info.dart';

const bool canPickRingtoneFile = true;

/// Id bao thuc do app quan ly nam trong [1, 2^30). Id co bit 2^30 la bao lai/thu chuong, khong bi dong bo xoa.
const int _extraBit = 0x40000000;
const Duration kSnooze = Duration(minutes: 10);

Future<String?> pickRingtoneFile() async {
  final res = await FilePicker.platform.pickFiles(type: FileType.audio);
  final p = res?.files.single.path;
  if (p == null) return null;
  final dir = await getApplicationDocumentsDirectory();
  final name = p.split(RegExp(r'[\\/]')).last;
  final dest = File('${dir.path}/ringtone_$name');
  await File(p).copy(dest.path);
  return 'file:${dest.path}';
}

final FlutterTts _previewTts = FlutterTts();

/// Danh sach giong doc tieng Viet dang co tren may.
Future<List<VoiceInfo>> listVoices() async {
  final out = <VoiceInfo>[];
  try {
    final raw = await _previewTts.getVoices;
    if (raw is List) {
      var n = 0;
      for (final v in raw) {
        if (v is! Map) continue;
        final name = (v['name'] ?? '').toString();
        final locale = (v['locale'] ?? '').toString();
        if (!locale.toLowerCase().startsWith('vi')) continue;
        n++;
        out.add(VoiceInfo('$name|$locale', 'Giọng $n ($name)'));
      }
    }
  } catch (e) {
    debugPrint('Lay danh sach giong loi: $e');
  }
  return out;
}

Future<void> _applyVoice(FlutterTts tts, String voice, String rate) async {
  await tts.setLanguage('vi-VN');
  if (voice.contains('|')) {
    final p = voice.split('|');
    await tts.setVoice({'name': p[0], 'locale': p[1]});
  }
  await tts.setSpeechRate(rateValue(rate));
  await tts.setVolume(1.0);
}

Future<void> previewVoice(String text, String voice, String rate) async {
  try {
    await _previewTts.stop();
    await _applyVoice(_previewTts, voice, rate);
    await _previewTts.speak(text);
  } catch (e) {
    debugPrint('Nghe thu giong loi: $e');
  }
}

class AlarmService {
  static final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
  static int? _showingId;
  static bool _syncing = false;
  static List<Reminder>? _pending;
  static Map<String, Note> _pendingNotes = {};

  static Future<void> init() async {
    await Alarm.init();
    Alarm.ringing.listen((set) {
      if (set.alarms.isEmpty) stopSpeech();
      for (final a in set.alarms) {
        startSpeech(a);
        _show(a);
      }
    });
  }

  // ---------------- Doc noi dung (chay doc lap voi man hinh chuong) ----------------
  static final FlutterTts _speakTts = FlutterTts();
  static int? _speechId;
  static int _speechToken = 0;

  static Future<void> startSpeech(AlarmSettings a) async {
    if (_speechId == a.id) return;
    var d = <String, dynamic>{};
    try {
      d = Map<String, dynamic>.from(jsonDecode(a.payload ?? '{}') as Map);
    } catch (_) {}
    if (d['s'] != true) return;
    final text = (d['t'] ?? '').toString().trim();
    if (text.isEmpty) return;
    _speechId = a.id;
    final token = ++_speechToken;
    final lead = ((d['lead'] ?? 0) as num) > 0;
    final count = ((d['sc'] ?? 3) as num).toInt(); // 0 = doc den khi tat chuong
    final gap = ((d['sg'] ?? 2) as num).toInt(); // 0 = lien tuc
    try {
      await _applyVoice(_speakTts, (d['v'] ?? '').toString(), (d['sr'] ?? 'normal').toString());
      await _speakTts.awaitSpeakCompletion(true);
      // Doi may on dinh mot chut de nhung tu dau khong bi nuot/giat.
      await Future.delayed(const Duration(milliseconds: 1200));
      var n = 0;
      while (token == _speechToken) {
        await _speakTts.speak(', ${lead ? 'Sắp đến giờ. $text' : text}');
        n++;
        if (count > 0 && n >= count) break;
        if (token != _speechToken) break;
        await Future.delayed(Duration(milliseconds: gap == 0 ? 300 : gap * 1000));
      }
    } catch (e) {
      debugPrint('Doc noi dung loi: $e');
    }
  }

  static Future<void> stopSpeech() async {
    _speechToken++;
    _speechId = null;
    try {
      await _speakTts.stop();
    } catch (_) {}
  }

  /// Luu gio cac chuong sap toi vao file nho de lan mo app sau biet "co the dang den gio chuong".
  static Future<void> _saveTimes(Iterable<AlarmSettings> list) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final entries = <Map<String, dynamic>>[];
      for (final a in list) {
        var d = <String, dynamic>{};
        try {
          d = Map<String, dynamic>.from(jsonDecode(a.payload ?? '{}') as Map);
        } catch (_) {}
        entries.add({
          'ms': a.dateTime.millisecondsSinceEpoch,
          't': (d['t'] ?? '').toString(),
          'at': (d['at'] ?? '').toString(),
          'lead': ((d['lead'] ?? 0) as num).toInt(),
        });
      }
      await File('${dir.path}/alarm_times.json').writeAsString(jsonEncode(entries));
    } catch (e) {
      debugPrint('Luu gio chuong loi: $e');
    }
  }

  /// Neu vua den gio mot chuong (trong vai chuc giay) thi tra ve thong tin de hien man hinh cho ngay.
  static Future<Map<String, dynamic>?> pendingRing() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File('${dir.path}/alarm_times.json');
      if (!await f.exists()) return null;
      final list = jsonDecode(await f.readAsString()) as List;
      final now = DateTime.now().millisecondsSinceEpoch;
      Map<String, dynamic>? best;
      for (final e in list) {
        final m = Map<String, dynamic>.from(e as Map);
        final ms = (m['ms'] as num).toInt();
        if (ms >= now - 90000 && ms <= now + 5000) {
          if (best == null || ms > (best['ms'] as num).toInt()) best = m;
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }

  static void _show(AlarmSettings a, [int tries = 0]) {
    if (_showingId == a.id) return;
    final nav = navKey.currentState;
    if (nav == null) {
      if (tries < 30) Future.delayed(const Duration(milliseconds: 300), () => _show(a, tries + 1));
      return;
    }
    _showingId = a.id;
    nav.push(MaterialPageRoute(builder: (_) => RingScreen(alarm: a))).then((_) {
      if (_showingId == a.id) _showingId = null;
    });
  }

  static Future<void> requestAll() async {
    try {
      await Permission.notification.request();
      await Permission.scheduleExactAlarm.request();
    } catch (e) {
      debugPrint('Xin quyen loi: $e');
    }
  }

  static int _idFor(String reminderId, String scheduleId) {
    int h = 0x811c9dc5;
    for (final c in '$reminderId|$scheduleId'.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    h &= 0x3FFFFFFF;
    return h == 0 ? 1 : h;
  }

  static String? _audioPath(String ringtone) {
    if (ringtone == 'default') return null;
    if (ringtone == 'vibrate') return ringtoneAsset('silent'); // file im lang, chi con rung
    if (ringtone.startsWith('file:')) {
      final p = ringtone.substring(5);
      return File(p).existsSync() ? p : null; // may khac khong co file -> dung am mac dinh
    }
    if (kRingtones.any((r) => r.id == ringtone)) return ringtoneAsset(ringtone);
    return null;
  }

  static AlarmSettings _settings({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String ringtone,
    required bool withSnooze,
    required Map<String, dynamic> payload,
  }) {
    return AlarmSettings(
      id: id,
      dateTime: when,
      assetAudioPath: _audioPath(ringtone),
      loopAudio: true,
      vibrate: true,
      warningNotificationOnKill: false,
      androidFullScreenIntent: true,
      allowSameSecondScheduling: true,
      androidSnoozeDuration: kSnooze,
      payload: jsonEncode(payload),
      // Khong dat am luong he thong (volume = null) de khong hien thanh chinh am luong khi tat chuong.
      volumeSettings: VolumeSettings.fade(
        fadeDuration: const Duration(seconds: 6),
        volumeEnforced: false,
      ),
      notificationSettings: NotificationSettings(
        title: title,
        body: body,
        stopButton: 'Tắt',
        androidSnoozeButton: withSnooze ? 'Báo lại 10 phút' : null,
      ),
    );
  }

  static AlarmSettings _make({
    required int id,
    required Reminder r,
    required Schedule s,
    required DateTime occ,
    required int lead,
    Note? note,
  }) {
    final noteText = r.note.trim();
    final noteShort = noteText.length > 120 ? '${noteText.substring(0, 120)}…' : noteText;
    final at = DateFormat('HH:mm').format(occ);
    final isLead = lead > 0;
    final title = r.title.isEmpty ? 'Nhắc việc' : r.title;
    final body = isLead
        ? 'Còn ${leadLabel(lead)} nữa (lúc $at)${noteShort.isEmpty ? '' : '\n$noteShort'}'
        : (noteShort.isEmpty ? 'Đã đến giờ nhắc việc' : noteShort);
    return _settings(
      id: id,
      when: isLead ? occ.subtract(Duration(minutes: lead)) : occ,
      title: isLead ? 'Sắp đến giờ: $title' : title,
      body: body,
      ringtone: r.ringtone,
      withSnooze: !isLead,
      payload: {
        't': r.title,
        'n': r.note,
        'r': r.ringtone,
        's': r.speak,
        'v': r.voice,
        'sr': s.rate,
        'sc': s.speakCount,
        'sg': s.speakGap,
        'sp': r.spaceId,
        'rid': r.id,
        'sid': s.id,
        'od': DateFormat('yyyy-MM-dd').format(occ),
        'at': at,
        'lead': lead,
        'nc': note?.summary ?? '',
      },
    );
  }

  /// Dua danh sach nhac viec (tu Firestore) ve dung tap bao thuc tren may.
  static Future<void> sync(List<Reminder> list, [Map<String, Note> notes = const {}]) async {
    _pending = list;
    _pendingNotes = notes;
    if (_syncing) return;
    _syncing = true;
    try {
      while (_pending != null) {
        final l = _pending!;
        _pending = null;
        await _doSync(l, _pendingNotes);
      }
    } catch (e) {
      debugPrint('Dong bo bao thuc loi: $e');
    } finally {
      _syncing = false;
    }
  }

  static const int _windowDays = 14;
  static const int _maxAlarms = 200;

  static Future<void> _doSync(List<Reminder> list, Map<String, Note> notes) async {
    final now = DateTime.now();
    final soon = now.add(const Duration(seconds: 3));
    final horizon = now.add(const Duration(days: _windowDays));
    final all = <int, AlarmSettings>{};
    final stamp = DateFormat('yyyyMMddHHmm');
    for (final r in list) {
      if (!r.enabled) continue;
      for (final s in r.schedules) {
        if (!s.enabled) continue;
        for (final occ in occurrences(s, now, horizon)) {
          final key = '${r.id}|${s.id}|${stamp.format(occ)}';
          if (occ.isAfter(soon)) {
            all[_idFor(key, 'm')] = _make(id: _idFor(key, 'm'), r: r, s: s, occ: occ, lead: 0, note: notes[r.noteId]);
          }
          if (s.lead > 0) {
            final lt = occ.subtract(Duration(minutes: s.lead));
            if (lt.isAfter(soon)) {
              final id = _idFor(key, 'l${s.lead}');
              all[id] = _make(id: id, r: r, s: s, occ: occ, lead: s.lead, note: notes[r.noteId]);
            }
          }
        }
      }
    }
    // Chi giu cac chuong gan nhat de khong qua nhieu.
    final sorted = all.entries.toList()
      ..sort((a, b) => a.value.dateTime.compareTo(b.value.dateTime));
    final desired = {for (final e in sorted.take(_maxAlarms)) e.key: e.value};
    await _saveTimes(desired.values);

    final existing = List<AlarmSettings>.from(await Future.value(Alarm.getAlarms()));
    for (final e in existing) {
      if (e.id >= _extraBit) continue;
      // Chi huy bao thuc chua den gio (khong dung vao chuong dang reo).
      if (!desired.containsKey(e.id) && e.dateTime.isAfter(now)) {
        await Alarm.stop(e.id);
      }
    }
    final byId = {for (final e in existing) e.id: e};
    for (final entry in desired.entries) {
      final old = byId[entry.key];
      if (old != null && old.payload == entry.value.payload && old.dateTime == entry.value.dateTime) {
        continue;
      }
      await Alarm.set(alarmSettings: entry.value);
    }
  }

  /// Bao lai [kSnooze] tu man hinh chuong.
  static Future<void> snooze(AlarmSettings a) async {
    await Alarm.stop(a.id);
    await Alarm.set(
      alarmSettings: a.copyWith(
        id: a.id | _extraBit,
        dateTime: DateTime.now().add(kSnooze),
      ),
    );
  }

  /// Thu chuong sau [seconds] giay.
  static Future<void> test({int seconds = 10, String ringtone = 'bell', bool speak = true}) async {
    final dt = DateTime.now().add(Duration(seconds: seconds));
    await Alarm.set(
      alarmSettings: _settings(
        id: _extraBit | 1,
        when: dt,
        title: 'Thử chuông nhắc việc',
        body: 'Đây là chuông thử',
        ringtone: ringtone,
        withSnooze: true,
        payload: {
          't': 'Thử chuông nhắc việc',
          'n': 'Đây là chuông thử',
          'r': ringtone,
          's': speak,
          'lead': 0,
          'sc': 3,
          'sg': 2,
          'sr': 'normal',
          'at': DateFormat('HH:mm').format(dt),
        },
      ),
    );
  }
}

// ======================= Man hinh chuong reo =======================
class RingScreen extends StatefulWidget {
  final AlarmSettings alarm;
  const RingScreen({super.key, required this.alarm});

  @override
  State<RingScreen> createState() => _RingScreenState();
}

class _RingScreenState extends State<RingScreen> {
  StreamSubscription? _sub;
  Map<String, dynamic> _data = {};

  bool get _isLead => ((_data['lead'] ?? 0) as num) > 0;
  bool get _canMarkDone => !_isLead && _data['rid'] != null && _data['sid'] != null && _data['od'] != null;

  @override
  void initState() {
    super.initState();
    try {
      _data = Map<String, dynamic>.from(jsonDecode(widget.alarm.payload ?? '{}') as Map);
    } catch (_) {}
    // Neu chuong bi tat tu thanh thong bao thi dong man hinh nay.
    _sub = Alarm.ringing.listen((set) {
      if (!set.alarms.any((a) => a.id == widget.alarm.id) && mounted) {
        _finish();
      }
    });
    AlarmService.startSpeech(widget.alarm); // neu chua doc thi bat dau doc
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  bool _finishing = false;

  /// Dung giong doc, dong man hinh chuong va dong luon app.
  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await AlarmService.stopSpeech();
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
    await SystemNavigator.pop();
  }

  Future<void> _stop() async {
    unawaited(AlarmService.stopSpeech());
    try {
      await Alarm.stop(widget.alarm.id);
    } catch (_) {}
    await _finish();
  }

  Future<void> _done() async {
    unawaited(AlarmService.stopSpeech());
    try {
      await Alarm.stop(widget.alarm.id); // tat chuong truoc, ghi du lieu sau
    } catch (_) {}
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && _canMarkDone) {
        final sp = (_data['sp'] ?? '').toString();
        await Repo(uid, spaceId: sp.isEmpty ? null : sp)
            .markDoneOccurrence(_data['rid'].toString(), _data['sid'].toString(), _data['od'].toString())
            .timeout(const Duration(seconds: 2));
      }
    } catch (e) {
      debugPrint('Danh dau xong loi: $e');
    }
    await _finish();
  }

  Future<void> _snooze() async {
    unawaited(AlarmService.stopSpeech());
    await AlarmService.snooze(widget.alarm);
    await _finish();
  }

  @override
  Widget build(BuildContext context) {
    final title = (_data['t'] ?? '').toString();
    final note = (_data['n'] ?? '').toString();
    final linkedNote = (_data['nc'] ?? '').toString();
    final time = (_data['at'] ?? DateFormat('HH:mm').format(widget.alarm.dateTime)).toString();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        backgroundColor: const Color(0xFF26215C),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const SizedBox(height: 24),
              Icon(_isLead ? Icons.notifications_active : Icons.alarm, size: 72, color: Colors.white),
              if (_isLead)
                const Text('Sắp đến giờ', style: TextStyle(fontSize: 20, color: Colors.white70)),
              Text(time,
                  style: const TextStyle(fontSize: 64, color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Text(title.isEmpty ? 'Nhắc việc' : title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, color: Colors.white)),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(children: [
                    if (note.isNotEmpty)
                      Text(note,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18, color: Colors.white70)),
                    if (linkedNote.isNotEmpty)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: const Color(0xFF3C3489), borderRadius: BorderRadius.circular(12)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Row(children: [
                            Icon(Icons.sticky_note_2_outlined, size: 16, color: Color(0xFFAFA9EC)),
                            SizedBox(width: 6),
                            Text('Ghi chú liên kết',
                                style: TextStyle(color: Color(0xFFAFA9EC), fontSize: 13)),
                          ]),
                          const SizedBox(height: 6),
                          Text(linkedNote,
                              style: const TextStyle(color: Color(0xFFCECBF6), fontSize: 16, height: 1.4)),
                        ]),
                      ),
                  ]),
                ),
              ),
              if (!_isLead) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: PressScale(child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                    onPressed: _snooze,
                    icon: const Icon(Icons.snooze),
                    label: const Text('Báo lại 10 phút', style: TextStyle(fontSize: 18)),
                  )),
                ),
                const SizedBox(height: 12),
              ],
              Row(children: [
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: PressScale(child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFA32D2D)),
                      onPressed: _stop,
                      icon: const Icon(Icons.alarm_off),
                      label: const Text('TẮT', style: TextStyle(fontSize: 18)),
                    )),
                  ),
                ),
                if (_canMarkDone) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: PressScale(child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3B6D11)),
                        onPressed: _done,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('ĐÃ XONG', style: TextStyle(fontSize: 18)),
                      )),
                    ),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ======================= Man hinh cai dat / quyen =======================
Widget buildSettingsPage() => const _SettingsPage();

class _SettingsPage extends StatefulWidget {
  const _SettingsPage();
  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> with WidgetsBindingObserver {
  Map<String, bool> _st = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final m = <String, bool>{};
    try {
      m['notif'] = await Permission.notification.isGranted;
      m['exact'] = await Permission.scheduleExactAlarm.isGranted;
      m['battery'] = await Permission.ignoreBatteryOptimizations.isGranted;
    } catch (_) {}
    if (mounted) setState(() => _st = m);
  }

  Widget _row(String key, String title, String sub, Future<void> Function() action, String btn) {
    final ok = _st[key] == true;
    return Card(
      child: ListTile(
        leading: Icon(ok ? Icons.check_circle : Icons.error_outline, color: ok ? Colors.green : Colors.orange),
        title: Text(title),
        subtitle: Text(sub),
        trailing: ok ? null : PressScale(child: FilledButton(onPressed: () async { await action(); await _refresh(); }, child: Text(btn))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt chuông báo')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Để chuông reo đúng giờ, kể cả khi khóa màn hình, hãy bật đủ các mục dưới đây.'),
        ),
        _row('notif', 'Thông báo', 'Cần để hiện nội dung nhắc việc', () async { await Permission.notification.request(); }, 'Cấp quyền'),
        _row('exact', 'Báo thức chính xác', 'Cần để chuông reo đúng phút (Android 12+)', () async { await Permission.scheduleExactAlarm.request(); }, 'Cấp quyền'),
        _row('battery', 'Không tối ưu pin', 'Tránh máy tự tắt app (Xiaomi, Oppo, Vivo, Samsung...)', () async { await Permission.ignoreBatteryOptimizations.request(); }, 'Cấp quyền'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.fullscreen),
            title: const Text('Hiện toàn màn hình khi khóa máy'),
            subtitle: const Text('Android 14+: vào Cài đặt ứng dụng → Thông báo / Quyền đặc biệt → bật "Thông báo toàn màn hình"'),
            trailing: PressScale(child: FilledButton(onPressed: openAppSettings, child: const Text('Mở cài đặt'))),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.phonelink_lock),
            title: const Text('Máy Oppo, Realme, Xiaomi, Vivo, Samsung: bật thêm'),
            subtitle: const Text(
                'Trong Cài đặt ứng dụng Nhắc việc, bật: Hiển thị trên màn hình khóa, Hiển thị cửa sổ bật lên khi chạy ở nền, Tự khởi động, và đặt Pin là Không hạn chế. Nhờ vậy màn hình chuông hiện đúng và nhanh khi khóa máy.'),
            trailing: PressScale(child: FilledButton(onPressed: openAppSettings, child: const Text('Mở cài đặt'))),
          ),
        ),
        const SizedBox(height: 16),
        PressScale(child: FilledButton.icon(
          onPressed: () async {
            await AlarmService.test(seconds: 10);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Chuông thử sẽ reo sau 10 giây. Hãy khóa màn hình để thử.')));
          },
          icon: const Icon(Icons.play_circle),
          label: const Text('Thử chuông sau 10 giây'),
        )),
      ]),
    );
  }
}
