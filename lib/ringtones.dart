class RingtoneInfo {
  final String id;
  final String name;
  const RingtoneInfo(this.id, this.name);
}

/// 'default' = am bao thuc mac dinh cua may. Nhac trong may luu dang 'file:/duong/dan'.
const List<RingtoneInfo> kRingtones = [
  RingtoneInfo('default', 'Âm báo thức mặc định của máy'),
  RingtoneInfo('vibrate', 'Chỉ rung (không phát nhạc)'),
  RingtoneInfo('bell', 'Chuông ngân'),
  RingtoneInfo('classic', 'Đồng hồ báo thức (bíp bíp)'),
  RingtoneInfo('melody', 'Giai điệu vui'),
  RingtoneInfo('soft', 'Nhẹ nhàng'),
  RingtoneInfo('gentle', 'Chuông gió'),
  RingtoneInfo('urgent', 'Còi khẩn cấp'),
  RingtoneInfo('harp', 'Đàn hạc'),
  RingtoneInfo('marimba', 'Marimba'),
  RingtoneInfo('sunrise', 'Bình minh'),
  RingtoneInfo('digital', 'Điện tử'),
  RingtoneInfo('piano', 'Piano nhẹ'),
  RingtoneInfo('musicbox', 'Hộp nhạc'),
];

String ringtoneAsset(String id) => 'assets/ringtones/$id.wav';
