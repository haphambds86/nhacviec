import 'package:flutter/material.dart';

import 'models.dart';

class CatColor {
  final Color bg; // nen (mau nhom)
  final Color fg; // mau icon/chu tren nen (tu dong tuong phan)
  final Color? _accent;
  const CatColor(this.bg, this.fg, [this._accent]);

  /// Mau dung cho chu/icon dat tren nen trung tinh (khong phai tren nen nhom).
  Color get accent => _accent ?? fg;
}

const List<CatColor> kCatColors = [
  CatColor(Color(0xFFE6F1FB), Color(0xFF185FA5)), // xanh duong
  CatColor(Color(0xFFE1F5EE), Color(0xFF0F6E56)), // xanh ngoc
  CatColor(Color(0xFFFAECE7), Color(0xFF993C1D)), // cam dat
  CatColor(Color(0xFFFBEAF0), Color(0xFF993556)), // hong
  CatColor(Color(0xFFFAEEDA), Color(0xFF854F0B)), // vang
  CatColor(Color(0xFFEEEDFE), Color(0xFF534AB7)), // tim
  CatColor(Color(0xFFEAF3DE), Color(0xFF3B6D11)), // xanh la
  CatColor(Color(0xFFEFEFEF), Color(0xFF5E5E5E)), // xam
];

/// Tat ca icon co the chon. Nguoi dung chon ra danh sach rieng cua minh (Palette.icons).
const Map<String, IconData> kAllIcons = {
  'work': Icons.work_outline,
  'home': Icons.home_outlined,
  'user': Icons.person_outline,
  'heart': Icons.favorite_border,
  'receipt': Icons.receipt_long_outlined,
  'book': Icons.menu_book_outlined,
  'star': Icons.star_border,
  'plane': Icons.flight_outlined,
  'cart': Icons.shopping_cart_outlined,
  'car': Icons.directions_car_outlined,
  'cake': Icons.cake_outlined,
  'pets': Icons.pets_outlined,
  'fitness': Icons.fitness_center_outlined,
  'money': Icons.savings_outlined,
  'alarm': Icons.alarm,
  'notifications': Icons.notifications_outlined,
  'school': Icons.school_outlined,
  'restaurant': Icons.restaurant_outlined,
  'cafe': Icons.local_cafe_outlined,
  'medication': Icons.medication_outlined,
  'hospital': Icons.local_hospital_outlined,
  'event': Icons.event_outlined,
  'celebration': Icons.celebration_outlined,
  'music': Icons.music_note_outlined,
  'movie': Icons.movie_outlined,
  'soccer': Icons.sports_soccer_outlined,
  'beach': Icons.beach_access_outlined,
  'payments': Icons.payments_outlined,
  'bank': Icons.account_balance_outlined,
  'build': Icons.build_outlined,
  'computer': Icons.computer_outlined,
  'phone': Icons.phone_outlined,
  'mail': Icons.email_outlined,
  'key': Icons.key_outlined,
  'bulb': Icons.lightbulb_outline,
  'bolt': Icons.bolt,
  'triangle': Icons.change_history,
  'truck': Icons.local_shipping_outlined,
  'water': Icons.water_drop_outlined,
  'flower': Icons.local_florist_outlined,
  'baby': Icons.child_care,
  'elderly': Icons.elderly,
  'bed': Icons.bed_outlined,
  'bus': Icons.directions_bus_outlined,
  'bike': Icons.directions_bike,
  'motorbike': Icons.two_wheeler,
  'gas': Icons.local_gas_station_outlined,
  'calendar': Icons.calendar_month_outlined,
  'timer': Icons.timer_outlined,
  'bookmark': Icons.bookmark_border,
  'flag': Icons.flag_outlined,
  'cleaning': Icons.cleaning_services_outlined,
  'laundry': Icons.local_laundry_service_outlined,
  'basket': Icons.shopping_basket_outlined,
  'gift': Icons.volunteer_activism_outlined,
  'trophy': Icons.emoji_events_outlined,
  'game': Icons.sports_esports_outlined,
  'camera': Icons.camera_alt_outlined,
  'palette': Icons.palette_outlined,
  'brush': Icons.brush_outlined,
  'code': Icons.code,
  'science': Icons.science_outlined,
  'eco': Icons.eco_outlined,
  'park': Icons.park_outlined,
  'sun': Icons.wb_sunny_outlined,
  'moon': Icons.nights_stay_outlined,
  'cloud': Icons.cloud_outlined,
  'pharmacy': Icons.local_pharmacy_outlined,
  'spa': Icons.spa_outlined,
  'map': Icons.map_outlined,
  'place': Icons.place_outlined,
  'hotel': Icons.hotel_outlined,
  'train': Icons.train_outlined,
  'tools': Icons.handyman_outlined,
  'electric': Icons.electrical_services,
  'tv': Icons.tv_outlined,
  'headphones': Icons.headphones_outlined,
  'hazard': Icons.warning_amber,
};

const List<String> kDefaultPaletteIcons = [
  'work', 'home', 'user', 'heart', 'receipt', 'book', 'star', 'plane', 'cart', 'car', 'cake', 'pets',
  'fitness', 'money', 'alarm', 'notifications', 'school', 'restaurant', 'cafe', 'medication', 'hospital',
  'event', 'celebration', 'music', 'beach', 'payments', 'build', 'computer', 'phone', 'mail', 'bulb',
  'flower', 'calendar', 'timer', 'flag', 'bus', 'bike', 'truck', 'triangle', 'hazard',
];

const List<int> kDefaultPaletteColors = [
  0xFF378ADD, 0xFF1D9E75, 0xFFD85A30, 0xFFD4537E, 0xFFBA7517, 0xFF7F77DD, 0xFF639922, 0xFF888780,
  0xFFE24B4A, 0xFF0F6E56, 0xFF185FA5, 0xFF993556, 0xFFEF9F27, 0xFF5DCAA5, 0xFF85B7EB, 0xFFAFA9EC,
  0xFFF0997B, 0xFF97C459,
];

Palette defaultPalette() => Palette(
    colors: List<int>.of(kDefaultPaletteColors), icons: List<String>.of(kDefaultPaletteIcons));

CatColor catColor(int i) => kCatColors[i < 0 ? 0 : (i >= kCatColors.length ? kCatColors.length - 1 : i)];
IconData catIcon(String key) => kAllIcons[key] ?? Icons.label_outline;

/// Mau cua nhom: dung mau nguoi dung chon (ARGB) hoac mau cu theo chi so.
CatColor catColorOf(Category? c) {
  if (c == null) return const CatColor(Color(0xFFEEEDFE), kPurple);
  if (c.colorValue != 0) {
    final base = Color(c.colorValue);
    // Nen = dung mau da chon; icon tu dong den hoac trang cho noi bat.
    final contrast = base.computeLuminance() > 0.55 ? const Color(0xFF1F1F1F) : Colors.white;
    return CatColor(base, contrast, _readable(base));
  }
  return catColor(c.color);
}

/// Lam dam mau neu qua sang de chu/icon van doc duoc tren nen nhat.
Color _readable(Color c) {
  final hsl = HSLColor.fromColor(c);
  return hsl.lightness > 0.45 ? hsl.withLightness(0.32).toColor() : c;
}

const Color kPurple = Color(0xFF534AB7);
const Color kRed = Color(0xFFE24B4A);

class NoteTheme {
  final Color bg;
  final Color ink;
  const NoteTheme(this.bg, this.ink);
}

const List<Color?> kNoteBg = [
  null, // theo giao dien sang/toi
  Color(0xFFEEEDFE),
  Color(0xFFFAEEDA),
  Color(0xFFE6F1FB),
  Color(0xFFE1F5EE),
  Color(0xFFFBEAF0),
];

NoteTheme noteTheme(BuildContext context, int i) {
  final c = (i < 0 || i >= kNoteBg.length) ? null : kNoteBg[i];
  if (c == null) {
    final cs = Theme.of(context).colorScheme;
    return NoteTheme(cs.surface, cs.onSurface);
  }
  return NoteTheme(c, const Color(0xFF26215C));
}

/// Mau the ghi chu: colorValue (ARGB) neu co, nguoc lai theo chi so cu.
NoteTheme noteThemeOf(BuildContext context, {int legacy = 0, int colorValue = 0}) {
  if (colorValue != 0) {
    return NoteTheme(
        Color.alphaBlend(Color(colorValue).withValues(alpha: 0.22), Colors.white), const Color(0xFF26215C));
  }
  return noteTheme(context, legacy);
}

/// Bieu tuong rieng (ve bang code) giong hinh nguoi dung gui: tam giac do, vach trang long nhau.
const String kHazardKey = 'hazard';

class _HazardPainter extends CustomPainter {
  const _HazardPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    final red = Paint()..color = const Color(0xFFED1C24);
    canvas.drawPath(
        Path()
          ..moveTo(p(0.5, 0).dx, p(0.5, 0).dy)
          ..lineTo(p(1, 1).dx, p(1, 1).dy)
          ..lineTo(p(0, 1).dx, p(0, 1).dy)
          ..close(),
        red);
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.028
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    final a = p(0.545, 0.165), b = p(0.184, 0.861), c = p(0.816, 0.861);
    final d = p(0.571, 0.4), e = p(0.408, 0.706), f = p(0.592, 0.706);
    canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(c.dx, c.dy)
          ..lineTo(d.dx, d.dy)
          ..lineTo(e.dx, e.dy)
          ..lineTo(f.dx, f.dy),
        line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Hien bieu tuong nhom: icon Material hoac icon ve rieng.
class CatIcon extends StatelessWidget {
  final String keyName;
  final double size;
  final Color? color;
  const CatIcon(this.keyName, {super.key, this.size = 24, this.color});
  @override
  Widget build(BuildContext context) {
    if (keyName == kHazardKey) {
      return SizedBox(
          width: size, height: size, child: const CustomPaint(painter: _HazardPainter()));
    }
    return Icon(catIcon(keyName), size: size, color: color);
  }
}

/// Logo cua ung dung Nhac viec (dung lam icon mac dinh cho nhac viec khong phan loai).
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 24});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: kPurple, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(Icons.alarm_on, color: Colors.white, size: size * 0.7),
    );
  }
}
