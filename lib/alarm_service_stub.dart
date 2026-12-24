import 'package:flutter/material.dart';
import 'models.dart';
import 'voice_info.dart';

const bool canPickRingtoneFile = false;
Future<String?> pickRingtoneFile() async => null;

Future<List<VoiceInfo>> listVoices() async => [];
Future<void> previewVoice(String text, String voice, String rate) async {}

class AlarmService {
  static final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
  static Future<void> init() async {}
  static Future<Map<String, dynamic>?> pendingRing() async => null;
  static Future<void> requestAll() async {}
  static Future<void> sync(List<Reminder> list, [Map<String, Note> notes = const {}]) async {}
}

Widget buildSettingsPage() => Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: const Center(child: Text('Chuông báo chỉ hoạt động trên điện thoại.')),
    );
