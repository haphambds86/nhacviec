// Tren Android dung ban "mobile", tren web (may tinh) dung ban "stub" (khong lam gi).
export 'alarm_service_stub.dart' if (dart.library.io) 'alarm_service_mobile.dart';
