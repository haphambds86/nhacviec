import 'dart:math' as math;

/// Chuyen duong lich -> am lich Viet Nam (mui gio UTC+7).
/// Thuat toan thien van cua Ho Ngoc Duc.
class LunarDate {
  final int day;
  final int month;
  final int year;
  final bool leap;
  const LunarDate(this.day, this.month, this.year, this.leap);
}

const double _tz = 7.0;
final Map<int, LunarDate> _cache = {};

int _jdFromDate(int dd, int mm, int yy) {
  final a = (14 - mm) ~/ 12;
  final y = yy + 4800 - a;
  final m = mm + 12 * a - 3;
  var jd = dd + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - y ~/ 100 + y ~/ 400 - 32045;
  if (jd < 2299161) {
    jd = dd + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - 32083;
  }
  return jd;
}

double _newMoon(int k) {
  final t = k / 1236.85;
  final t2 = t * t;
  final t3 = t2 * t;
  const dr = math.pi / 180;
  var jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * t2 - 0.000000155 * t3;
  jd1 += 0.00033 * math.sin((166.56 + 132.87 * t - 0.009173 * t2) * dr);
  final m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3;
  final mpr = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3;
  final f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3;
  var c1 = (0.1734 - 0.000393 * t) * math.sin(m * dr) + 0.0021 * math.sin(2 * dr * m);
  c1 = c1 - 0.4068 * math.sin(mpr * dr) + 0.0161 * math.sin(dr * 2 * mpr);
  c1 = c1 - 0.0004 * math.sin(dr * 3 * mpr);
  c1 = c1 + 0.0104 * math.sin(dr * 2 * f) - 0.0051 * math.sin(dr * (m + mpr));
  c1 = c1 - 0.0074 * math.sin(dr * (m - mpr)) + 0.0004 * math.sin(dr * (2 * f + m));
  c1 = c1 - 0.0004 * math.sin(dr * (2 * f - m)) - 0.0006 * math.sin(dr * (2 * f + mpr));
  c1 = c1 + 0.0010 * math.sin(dr * (2 * f - mpr)) + 0.0005 * math.sin(dr * (2 * mpr + m));
  final double dt = t < -11
      ? 0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t * t3
      : -0.000278 + 0.000265 * t + 0.000262 * t2;
  return jd1 + c1 - dt;
}

double _sunLongitude(double jdn) {
  final t = (jdn - 2451545.0) / 36525;
  final t2 = t * t;
  const dr = math.pi / 180;
  final m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2;
  final l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2;
  var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * math.sin(dr * m);
  dl += (0.019993 - 0.000101 * t) * math.sin(dr * 2 * m) + 0.000290 * math.sin(dr * 3 * m);
  var l = l0 + dl;
  final omega = 125.04 - 1934.136 * t;
  l = l - 0.00569 - 0.00478 * math.sin(omega * dr);
  l = l * dr;
  l = l - math.pi * 2 * (l / (math.pi * 2)).toInt();
  return l;
}

int _getSunLongitude(int dayNumber) =>
    (_sunLongitude(dayNumber - 0.5 - _tz / 24.0) / math.pi * 6).toInt();

int _getNewMoonDay(int k) => (_newMoon(k) + 0.5 + _tz / 24.0).toInt();

int _getLunarMonth11(int yy) {
  final off = _jdFromDate(31, 12, yy) - 2415021;
  final k = (off / 29.530588853).toInt();
  var nm = _getNewMoonDay(k);
  if (_getSunLongitude(nm) >= 9) nm = _getNewMoonDay(k - 1);
  return nm;
}

int _getLeapMonthOffset(int a11) {
  final k = ((a11 - 2415021.076998695) / 29.530588853 + 0.5).toInt();
  var i = 1;
  var arc = _getSunLongitude(_getNewMoonDay(k + i));
  int last;
  do {
    last = arc;
    i++;
    arc = _getSunLongitude(_getNewMoonDay(k + i));
  } while (arc != last && i < 14);
  return i - 1;
}

LunarDate _convert(int dd, int mm, int yy) {
  final dayNumber = _jdFromDate(dd, mm, yy);
  final k = ((dayNumber - 2415021.076998695) / 29.530588853).toInt();
  var monthStart = _getNewMoonDay(k + 1);
  if (monthStart > dayNumber) monthStart = _getNewMoonDay(k);
  var a11 = _getLunarMonth11(yy);
  var b11 = a11;
  int lunarYear;
  if (a11 >= monthStart) {
    lunarYear = yy;
    a11 = _getLunarMonth11(yy - 1);
  } else {
    lunarYear = yy + 1;
    b11 = _getLunarMonth11(yy + 1);
  }
  final lunarDay = dayNumber - monthStart + 1;
  final diff = ((monthStart - a11) / 29).toInt();
  var leap = false;
  var lunarMonth = diff + 11;
  if (b11 - a11 > 365) {
    final leapDiff = _getLeapMonthOffset(a11);
    if (diff >= leapDiff) {
      lunarMonth = diff + 10;
      if (diff == leapDiff) leap = true;
    }
  }
  if (lunarMonth > 12) lunarMonth -= 12;
  if (lunarMonth >= 11 && diff < 4) lunarYear -= 1;
  return LunarDate(lunarDay, lunarMonth, lunarYear, leap);
}

LunarDate solarToLunar(DateTime d) {
  final key = d.year * 10000 + d.month * 100 + d.day;
  final hit = _cache[key];
  if (hit != null) return hit;
  if (_cache.length > 6000) _cache.clear();
  return _cache[key] = _convert(d.day, d.month, d.year);
}

/// Ngay [d] la ngay cuoi cung cua thang am lich (29 hoac 30).
bool isLastDayOfLunarMonth(DateTime d) =>
    solarToLunar(DateTime(d.year, d.month, d.day + 1)).day == 1;

const List<String> _can = ['Giáp', 'Ất', 'Bính', 'Đinh', 'Mậu', 'Kỷ', 'Canh', 'Tân', 'Nhâm', 'Quý'];
const List<String> _chi = [
  'Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', 'Tuất', 'Hợi'
];

String lunarYearName(int y) => '${_can[(y + 6) % 10]} ${_chi[(y + 8) % 12]}';

/// Vi du: "Âm lịch: 1/1 (năm Bính Ngọ)".
String lunarLabel(DateTime d) {
  final l = solarToLunar(d);
  return 'Âm lịch: ${l.day}/${l.month}${l.leap ? ' nhuận' : ''} (năm ${lunarYearName(l.year)})';
}
