const Map<String, String> _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

/// Bo dau tieng Viet + chu thuong, de tim kiem khong can go dau.
String fold(String s) {
  var t = s.toLowerCase();
  _groups.forEach((k, v) {
    for (final c in v.split('')) {
      t = t.replaceAll(c, k);
    }
  });
  return t;
}
