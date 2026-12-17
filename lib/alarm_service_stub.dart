import 'package:flutter/material.dart';
import 'models.dart';

const bool canPickRingtoneFile = false;
Future<String?> pickRingtoneFile() async => null;

class AlarmService {
  static final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
  static Future<void> init() async {}
  static Future<void> requestAll() async {}
  static Future<void> sync(List<Reminder> list) async {}
}

Widget buildSettingsPage() => Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: const Center(child: Text('Chuông báo chỉ hoạt động trên điện thoại.')),
    );
