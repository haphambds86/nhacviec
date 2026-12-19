import 'package:intl/intl.dart';
import 'lunar.dart';
import 'models.dart';

const List<String> kWeekdayNames = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
const Map<String, String> kRepeatNames = {
  'none': 'Không lặp lại',
  'daily': 'Hằng ngày',
  'weekly': 'Hằng tuần',
  'monthly': 'Hằng tháng',
  'yearly': 'Hằng năm',
};
const List<int> kLeadOptions = [0, 5, 15, 30, 60, 1440];

String leadLabel(int m) {
  if (m == 0) return 'Không nhắc trước';
  if (m < 60) return '$m phút';
  if (m < 1440) return '${m ~/ 60} giờ';
  return '${m ~/ 1440} ngày';
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _nextDay(DateTime d) => DateTime(d.year, d.month, d.day + 1);
int _lastDayOfMonth(DateTime d) => DateTime(d.year, d.month + 1, 0).day;

DateTime _at(Schedule s, DateTime day) {
  final p = s.time.split(':');
  return DateTime(day.year, day.month, day.day, int.parse(p[0]), int.parse(p[1]));
}

/// Ngay [day] co roi vao quy tac lap cua [s] khong (khong xet da xong hay chua).
bool occursOn(Schedule s, DateTime day) {
  final st = _day(DateTime.parse(s.date));
  final d = _day(day);
  if (d.isBefore(st)) return false;
  switch (s.repeat) {
    case 'daily':
      return true;
    case 'weekly':
      final wds = s.weekdays.isEmpty ? [st.weekday] : s.weekdays;
      return wds.contains(d.weekday);
    case 'monthly':
      if (s.calendar == 'lunar') return _lunarMatch(s, d);
      final last = _lastDayOfMonth(d);
      return d.day == (st.day > last ? last : st.day);
    case 'yearly':
      if (s.calendar == 'lunar') return _lunarMatch(s, d);
      if (d.month != st.month) return false;
      final last = _lastDayOfMonth(d);
      return d.day == (st.day > last ? last : st.day);
    default:
      return d == st;
  }
}

/// Quy tac lap theo am lich: dung ngay am (thang thieu thi lay ngay cuoi thang neu ngay dat la 30).
bool _lunarMatch(Schedule s, DateTime d) {
  final l = solarToLunar(d);
  final dayOk = l.day == s.lday || (l.day < s.lday && isLastDayOfLunarMonth(d));
  if (!dayOk) return false;
  if (s.repeat == 'yearly') return l.month == s.lmonth && l.leap == s.lleap;
  return true;
}

bool _undone(Schedule s, DateTime day) {
  if (!occursOn(s, day)) return false;
  final dd = s.doneDate;
  if (dd == null) return true;
  return _day(day).isAfter(_day(DateTime.parse(dd)));
}

/// Viec mot lan va da danh dau xong.
bool isOneTimeDone(Schedule s) =>
    s.repeat == 'none' && !_undone(s, DateTime.parse(s.date));

/// Cac lan nhac trong khoang (from, to], bo qua cac lan da xong.
List<DateTime> occurrences(Schedule s, DateTime from, DateTime to) {
  final res = <DateTime>[];
  var day = _day(from);
  final last = _day(to);
  while (!day.isAfter(last)) {
    if (_undone(s, day)) {
      final dt = _at(s, day);
      if (dt.isAfter(from) && !dt.isAfter(to)) res.add(dt);
    }
    day = _nextDay(day);
  }
  return res;
}

/// Lan nhac ke tiep sau [after] (chua xong), hoac null.
DateTime? nextOccurrence(Schedule s, DateTime after, {int horizonDays = 800}) {
  var day = _day(after);
  final st = _day(DateTime.parse(s.date));
  if (day.isBefore(st)) day = st;
  for (var i = 0; i < horizonDays; i++) {
    if (_undone(s, day)) {
      final dt = _at(s, day);
      if (dt.isAfter(after)) return dt;
    }
    if (s.repeat == 'none') return null;
    day = _nextDay(day);
  }
  return null;
}

/// Ngay cua lan nhac chua xong dau tien (dung cho nut "Da xong").
DateTime? nextUndoneDate(Schedule s, {int horizonDays = 800}) {
  var day = _day(DateTime.parse(s.date));
  final dd = s.doneDate;
  if (dd != null) {
    final nd = _nextDay(DateTime.parse(dd));
    if (nd.isAfter(day)) day = nd;
  }
  for (var i = 0; i < horizonDays; i++) {
    if (occursOn(s, day)) return day;
    if (s.repeat == 'none') return null;
    day = _nextDay(day);
  }
  return null;
}

String repeatLabel(Schedule s) {
  switch (s.repeat) {
    case 'daily':
      return 'Hằng ngày';
    case 'weekly':
      final st = DateTime.parse(s.date);
      final w = s.weekdays.isEmpty ? [st.weekday] : (List<int>.of(s.weekdays)..sort());
      return 'Hằng tuần: ${w.map((d) => kWeekdayNames[d - 1]).join(', ')}';
    case 'monthly':
      if (s.calendar == 'lunar') return 'Hằng tháng âm lịch, ngày ${s.lday}';
      return 'Hằng tháng, ngày ${DateTime.parse(s.date).day}';
    case 'yearly':
      if (s.calendar == 'lunar') {
        return 'Hằng năm âm lịch, ${s.lday}/${s.lmonth}${s.lleap ? ' nhuận' : ''}';
      }
      return 'Hằng năm, ${DateFormat('dd-MM').format(DateTime.parse(s.date))}';
    default:
      return s.displayDate;
  }
}

String chipText(Schedule s, DateTime now) {
  final done = s.repeat == 'none' && isOneTimeDone(s);
  final b = StringBuffer(done ? '✓ ' : '');
  if (s.repeat == 'none') {
    b.write('${s.displayDate}  ${s.time}');
  } else {
    b.write('${repeatLabel(s)}  ${s.time}');
    final n = nextOccurrence(s, now);
    if (n != null) b.write('  ·  tiếp: ${DateFormat('dd-MM').format(n)}');
  }
  if (s.lead > 0) b.write('  ·  trước ${leadLabel(s.lead)}');
  return b.toString();
}

enum RStatus { upcoming, past, done, off }

RStatus statusOf(Reminder r, DateTime now) {
  if (!r.enabled) return RStatus.off;
  if (r.schedules.isNotEmpty && r.schedules.every((s) => s.repeat == 'none' && isOneTimeDone(s))) {
    return RStatus.done;
  }
  for (final s in r.schedules) {
    if (s.enabled && nextOccurrence(s, now) != null) return RStatus.upcoming;
  }
  return RStatus.past;
}

/// Lan nhac ke tiep som nhat cua mot nhac viec (chi tinh cac gio dang bat).
DateTime? nextOfReminder(Reminder r, DateTime now) {
  DateTime? best;
  for (final s in r.schedules) {
    if (!s.enabled) continue;
    final n = nextOccurrence(s, now);
    if (n != null && (best == null || n.isBefore(best))) best = n;
  }
  return best;
}

String relDay(DateTime d, DateTime now) {
  final a = DateTime(d.year, d.month, d.day);
  final b = DateTime(now.year, now.month, now.day);
  final diff = a.difference(b).inDays;
  if (diff == 0) return 'Hôm nay';
  if (diff == 1) return 'Ngày mai';
  return DateFormat('dd-MM-yyyy').format(d);
}

DateTime _lastTime(Reminder r) {
  DateTime best = DateTime.fromMillisecondsSinceEpoch(0);
  for (final s in r.schedules) {
    final d = s.dateTime;
    if (d.isAfter(best)) best = d;
  }
  return best;
}

/// Sap xep tu dong: sap toi (gan -> xa, theo ngay roi gio), roi da qua (moi nhat truoc), da xong, da tat.
List<Reminder> sortByTime(List<Reminder> list, DateTime now) {
  int group(RStatus st) {
    switch (st) {
      case RStatus.upcoming:
        return 0;
      case RStatus.past:
        return 1;
      case RStatus.done:
        return 2;
      case RStatus.off:
        return 3;
    }
  }

  final info = <String, (int, DateTime)>{};
  for (final r in list) {
    final st = statusOf(r, now);
    final g = group(st);
    final next = nextOfReminder(r, now);
    final key = (g == 0 || g == 3) && next != null ? next : _lastTime(r);
    info[r.id] = (g, key);
  }
  final out = List<Reminder>.of(list);
  out.sort((a, b) {
    final ia = info[a.id]!;
    final ib = info[b.id]!;
    if (ia.$1 != ib.$1) return ia.$1.compareTo(ib.$1);
    final c = (ia.$1 == 1 || ia.$1 == 2) ? ib.$2.compareTo(ia.$2) : ia.$2.compareTo(ib.$2);
    return c != 0 ? c : a.order.compareTo(b.order);
  });
  return out;
}
