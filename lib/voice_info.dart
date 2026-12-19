class VoiceInfo {
  /// Dang 'ten|ngon_ngu', dung de chon giong trong may.
  final String id;
  final String label;
  const VoiceInfo(this.id, this.label);
}

const Map<String, String> kRateNames = {
  'slow': 'Chậm',
  'normal': 'Vừa',
  'fast': 'Nhanh',
};

double rateValue(String r) {
  switch (r) {
    case 'slow':
      return 0.35;
    case 'fast':
      return 0.6;
    default:
      return 0.45;
  }
}

/// Khoang cach giua cac lan doc (giay). 0 = lien tuc.
const List<int> kGapOptions = [10, 8, 6, 4, 2, 1, 0];

String gapLabel(int g) => g == 0 ? 'Liên tục' : '$g giây';
