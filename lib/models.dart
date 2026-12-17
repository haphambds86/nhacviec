import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

/// Mot lan nhac: ngay luu dang yyyy-MM-dd, gio luu dang HH:mm (tranh loi mui gio).
class Schedule {
  String id;
  String date;
  String time;
  bool enabled;

  Schedule({required this.id, required this.date, required this.time, this.enabled = true});

  factory Schedule.fromMap(Map<String, dynamic> m) => Schedule(
        id: (m['id'] ?? '') as String,
        date: (m['date'] ?? '') as String,
        time: (m['time'] ?? '00:00') as String,
        enabled: (m['enabled'] ?? true) as bool,
      );

  Map<String, dynamic> toMap() => {'id': id, 'date': date, 'time': time, 'enabled': enabled};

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
  double order;
  bool enabled;
  List<Schedule> schedules;
  String ringtone; // dung o Giai doan C
  bool speak; // doc noi dung bang giong Google, dung o Giai doan C

  Reminder({
    required this.id,
    this.title = '',
    this.note = '',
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
        'order': order,
        'enabled': enabled,
        'schedules': schedules.map((s) => s.toMap()).toList(),
        'ringtone': ringtone,
        'speak': speak,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}
