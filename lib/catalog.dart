import 'package:flutter/material.dart';

class CatColor {
  final Color bg;
  final Color fg;
  const CatColor(this.bg, this.fg);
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

const Map<String, IconData> kCatIcons = {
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
};

CatColor catColor(int i) => kCatColors[i < 0 ? 0 : (i >= kCatColors.length ? kCatColors.length - 1 : i)];
IconData catIcon(String key) => kCatIcons[key] ?? Icons.label_outline;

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
