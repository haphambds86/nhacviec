import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

/// Nhom (phan loai). Reminder.category luu theo TEN nhom.
class Category {
  String id;
  String name;
  int color; // chi so cu trong kCatColors (dung khi colorValue = 0)
  int colorValue; // mau ARGB do nguoi dung chon (0 = dung chi so cu)
  String icon; // khoa trong kAllIcons
  double order;

  Category(
      {required this.id,
      required this.name,
      this.color = 5,
      this.colorValue = 0,
      this.icon = 'star',
      this.order = 0});

  factory Category.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Category(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      color: ((d['color'] ?? 5) as num).toInt(),
      colorValue: ((d['colorValue'] ?? 0) as num).toInt(),
      icon: (d['icon'] ?? 'star') as String,
      order: ((d['order'] ?? 0) as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() =>
      {'name': name, 'color': color, 'colorValue': colorValue, 'icon': icon, 'order': order};
}

List<Category> defaultCategories() => [
      Category(id: 'default_cv', name: 'Công việc', color: 0, icon: 'work', order: 1),
      Category(id: 'default_gd', name: 'Gia đình', color: 3, icon: 'home', order: 2),
      Category(id: 'default_cn', name: 'Cá nhân', color: 5, icon: 'user', order: 3),
      Category(id: 'default_sk', name: 'Sức khỏe', color: 1, icon: 'heart', order: 4),
      Category(id: 'default_hd', name: 'Hóa đơn', color: 4, icon: 'receipt', order: 5),
    ];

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
  String calendar; // solar | lunar (lunar chi dung khi lap hang thang / hang nam)
  int lday;
  int lmonth;
  bool lleap;
  int speakCount; // so lan doc (0 = doc den khi tat chuong)
  int speakGap; // giay giua 2 lan doc (0 = lien tuc)
  String rate; // toc do doc: slow | normal | fast

  Schedule({
    required this.id,
    required this.date,
    required this.time,
    this.enabled = true,
    this.repeat = 'none',
    List<int>? weekdays,
    this.lead = 0,
    this.doneDate,
    this.calendar = 'solar',
    this.lday = 1,
    this.lmonth = 1,
    this.lleap = false,
    this.speakCount = 3,
    this.speakGap = 2,
    this.rate = 'normal',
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
        calendar: (m['calendar'] ?? 'solar') as String,
        lday: ((m['lday'] ?? 1) as num).toInt(),
        lmonth: ((m['lmonth'] ?? 1) as num).toInt(),
        lleap: (m['lleap'] ?? false) as bool,
        speakCount: ((m['speakCount'] ?? 3) as num).toInt(),
        speakGap: ((m['speakGap'] ?? 2) as num).toInt(),
        rate: (m['rate'] ?? 'normal') as String,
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
        'calendar': calendar,
        'lday': lday,
        'lmonth': lmonth,
        'lleap': lleap,
        'speakCount': speakCount,
        'speakGap': speakGap,
        'rate': rate,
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
  String voice; // 'ten|ngon_ngu' hoac rong = mac dinh
  String rate; // slow | normal | fast
  String noteId; // ghi chu lien ket ('' = khong)
  String spaceId = ''; // khong luu: '' = danh sach ca nhan, khac = id danh sach chung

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
    this.voice = '',
    this.rate = 'normal',
    this.noteId = '',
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
      voice: (d['voice'] ?? '') as String,
      rate: (d['rate'] ?? 'normal') as String,
      noteId: (d['noteId'] ?? '') as String,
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
        'voice': voice,
        'rate': rate,
        'noteId': noteId,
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
        'voice': voice,
        'rate': rate,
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
        voice: (d['voice'] ?? '').toString(),
        rate: (d['rate'] ?? 'normal').toString(),
      );
}


class NoteItem {
  String id;
  String text;
  bool done;
  NoteItem({required this.id, this.text = '', this.done = false});

  factory NoteItem.fromMap(Map<String, dynamic> m) => NoteItem(
        id: (m['id'] ?? '') as String,
        text: (m['text'] ?? '') as String,
        done: (m['done'] ?? false) as bool,
      );

  Map<String, dynamic> toMap() => {'id': id, 'text': text, 'done': done};
}

/// Ghi chu. order nho hon = hien truoc. deleted = nam trong thung rac.
class Note {
  String id;
  String title;
  String content;
  List<NoteItem> items;
  int color; // chi so cu trong kNoteBg
  int colorValue; // mau ARGB (0 = dung chi so cu / mac dinh)
  bool pinned;
  String category;
  double order;
  bool deleted;
  int deletedAt; // mili giay
  String spaceId = ''; // khong luu

  Note({
    required this.id,
    this.title = '',
    this.content = '',
    List<NoteItem>? items,
    this.color = 0,
    this.colorValue = 0,
    this.pinned = false,
    this.category = '',
    required this.order,
    this.deleted = false,
    this.deletedAt = 0,
  }) : items = items ?? [];

  factory Note.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Note(
      id: doc.id,
      title: (d['title'] ?? '') as String,
      content: (d['content'] ?? '') as String,
      items: ((d['items'] ?? []) as List)
          .map((e) => NoteItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      color: ((d['color'] ?? 0) as num).toInt(),
      colorValue: ((d['colorValue'] ?? 0) as num).toInt(),
      pinned: (d['pinned'] ?? false) as bool,
      category: (d['category'] ?? '') as String,
      order: ((d['order'] ?? 0) as num).toDouble(),
      deleted: (d['deleted'] ?? false) as bool,
      deletedAt: ((d['deletedAt'] ?? 0) as num).toInt(),
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'content': content,
        'items': items.map((i) => i.toMap()).toList(),
        'color': color,
        'colorValue': colorValue,
        'pinned': pinned,
        'category': category,
        'order': order,
        'deleted': deleted,
        'deletedAt': deletedAt,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> toBackup() => {
        'title': title,
        'content': content,
        'items': items.map((i) => i.toMap()).toList(),
        'color': color,
        'colorValue': colorValue,
        'pinned': pinned,
        'category': category,
      };

  factory Note.fromBackup(Map<String, dynamic> d, String id, double order) => Note(
        id: id,
        title: (d['title'] ?? '').toString(),
        content: (d['content'] ?? '').toString(),
        items: ((d['items'] ?? []) as List)
            .map((e) => NoteItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        color: ((d['color'] ?? 0) as num).toInt(),
        colorValue: ((d['colorValue'] ?? 0) as num).toInt(),
        pinned: (d['pinned'] ?? false) as bool,
        category: (d['category'] ?? '').toString(),
        order: order,
      );

  bool get isEmpty =>
      title.trim().isEmpty && content.trim().isEmpty && items.every((i) => i.text.trim().isEmpty);

  /// Tieu de hien thi (neu khong co tieu de thi lay dong dau noi dung).
  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    final first = content.trim().split('\n').first;
    if (first.isNotEmpty) return first;
    for (final i in items) {
      if (i.text.trim().isNotEmpty) return i.text.trim();
    }
    return '(ghi chú trống)';
  }

  /// Noi dung rut gon de hien tren man hinh chuong.
  String get summary {
    final b = StringBuffer();
    if (title.trim().isNotEmpty) b.writeln(title.trim());
    if (content.trim().isNotEmpty) b.writeln(content.trim());
    for (final i in items) {
      if (i.text.trim().isNotEmpty) b.writeln('${i.done ? '☑' : '☐'} ${i.text.trim()}');
    }
    final s = b.toString().trim();
    return s.length > 400 ? '${s.substring(0, 400)}…' : s;
  }

  String get searchText => '$title\n$content\n${items.map((i) => i.text).join('\n')}';
}


/// Danh sach chung (khong gian chia se). members/invitedEmails la danh sach uid / email.
class Space {
  String id;
  String name;
  String ownerUid;
  List<String> members;
  Map<String, String> memberEmails; // uid -> email
  List<String> invitedEmails;

  Space({
    required this.id,
    required this.name,
    required this.ownerUid,
    List<String>? members,
    Map<String, String>? memberEmails,
    List<String>? invitedEmails,
  })  : members = members ?? [],
        memberEmails = memberEmails ?? {},
        invitedEmails = invitedEmails ?? [];

  factory Space.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Space(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      ownerUid: (d['ownerUid'] ?? '') as String,
      members: ((d['members'] ?? []) as List).map((e) => e.toString()).toList(),
      memberEmails: {
        for (final e in ((d['memberEmails'] ?? {}) as Map).entries) e.key.toString(): e.value.toString()
      },
      invitedEmails: ((d['invitedEmails'] ?? []) as List).map((e) => e.toString()).toList(),
    );
  }
}


/// Bang mau va icon cua nguoi dung (dung khi tao nhom, ghi chu). Luu trong cai dat ca nhan.
class Palette {
  List<int> colors; // ARGB
  List<String> icons;
  List<int> trash; // mau da xoa (kho de khoi phuc)
  Palette({required this.colors, required this.icons, List<int>? trash}) : trash = trash ?? [];
}
