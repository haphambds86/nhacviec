import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

const List<String> kCategories = ['Công việc', 'Gia đình', 'Cá nhân', 'Sức khỏe', 'Hóa đơn'];

/// Mot lan nhac. Ngay luu dang yyyy-MM-dd, gio luu dang HH:mm (tranh loi mui gio).
/// repeat: none | daily | weekly | monthly | yearly. date = ngay bat dau (hoac ngay duy nhat).
/// weekdays: 1=T2 ... 7=CN (chi dung khi weekly). lead: nhac truoc (phut), 0 = khong.
/// doneDate: ngay (yyyy-MM-dd) cua lan nhac moi nhat da danh dau xong.
class Schedule {
  String id;
  String date;
  String time;
  bool enabled;
  String repeat;
  List<int> weekdays;
  int lead;
  String? doneDate;

  Schedule({
    required this.id,
    required this.date,
    required this.time,
    this.enabled = true,
    this.repeat = 'none',
    List<int>? weekdays,
    this.lead = 0,
    this.doneDate,
  }) : weekdays = weekdays ?? [];

  factory Schedule.fromMap(Map<String, dynamic> m) => Schedule(
        id: (m['id'] ?? '') as String,
        date: (m['date'] ?? '') as String,
        time: (m['time'] ?? '00:00') as String,
        enabled: (m['enabled'] ?? true) as bool,
        repeat: (m['repeat'] ?? 'none') as String,
        weekdays: ((m['weekdays'] ?? []) as List).map((e) => (e as num).toInt()).toList(),
        lead: ((m['lead'] ?? 0) as num).toInt(),
        doneDate: m['doneDate'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date,
        'time': time,
        'enabled': enabled,
        'repeat': repeat,
        'weekdays': weekdays,
        'lead': lead,
        'doneDate': doneDate,
      };

  Schedule copy() => Schedule.fromMap(toMap());

  DateTime get dateTime {
    final d = DateTime.parse(date);
    final p = time.split(':');
    return DateTime(d.year, d.month, d.day, int.parse(p[0]), int.parse(p[1]));
  }

  String get displayDate => DateFormat('dd-MM-yyyy').format(DateTime.parse(date));
}

class Reminder {
  String id;
  String title;
  String note;
  String category;
  double order;
  bool enabled;
  List<Schedule> schedules;
  String ringtone;
  bool speak;

  Reminder({
    required this.id,
    this.title = '',
    this.note = '',
    this.category = '',
    required this.order,
    this.enabled = true,
    List<Schedule>? schedules,
    this.ringtone = 'default',
    this.speak = true,
  }) : schedules = schedules ?? [];

  factory Reminder.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Reminder(
      id: doc.id,
      title: (d['title'] ?? '') as String,
      note: (d['note'] ?? '') as String,
      category: (d['category'] ?? '') as String,
      order: ((d['order'] ?? 0) as num).toDouble(),
      enabled: (d['enabled'] ?? true) as bool,
      schedules: ((d['schedules'] ?? []) as List)
          .map((e) => Schedule.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      ringtone: (d['ringtone'] ?? 'default') as String,
      speak: (d['speak'] ?? true) as bool,
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'note': note,
        'category': category,
        'order': order,
        'enabled': enabled,
        'schedules': schedules.map((s) => s.toMap()).toList(),
        'ringtone': ringtone,
        'speak': speak,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  /// Dang luu ra file sao luu (khong co id, order, updatedAt).
  Map<String, dynamic> toBackup() => {
        'title': title,
        'note': note,
        'category': category,
        'enabled': enabled,
        'schedules': schedules.map((s) => s.toMap()).toList(),
        'ringtone': ringtone,
        'speak': speak,
      };

  factory Reminder.fromBackup(Map<String, dynamic> d, String id, double order) => Reminder(
        id: id,
        title: (d['title'] ?? '').toString(),
        note: (d['note'] ?? '').toString(),
        category: (d['category'] ?? '').toString(),
        order: order,
        enabled: (d['enabled'] ?? true) as bool,
        schedules: ((d['schedules'] ?? []) as List)
            .map((e) => Schedule.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        ringtone: (d['ringtone'] ?? 'default').toString(),
        speak: (d['speak'] ?? true) as bool,
      );
}
