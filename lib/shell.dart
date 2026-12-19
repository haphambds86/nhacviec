import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'alarm_hub.dart';
import 'alarm_service.dart';
import 'home_screen.dart';
import 'notes_screen.dart';
import 'repo.dart';
import 'spaces_screen.dart';

/// Khung chinh: thanh duoi (dien thoai) hoac thanh ben trai (may tinh) de chuyen Nhac viec / Ghi chu.
/// Giu danh sach dang xem (ca nhan hoac chung) va bo lap lich chuong cho tat ca danh sach.
class AppShell extends StatefulWidget {
  final User user;
  const AppShell({super.key, required this.user});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _i = 0;
  late final Repo _personal;
  late final SpaceRepo _spaces;
  late final AlarmHub _hub;
  late Repo _repo;
  String? _spaceId;
  String _spaceName = '';

  @override
  void initState() {
    super.initState();
    final uid = widget.user.uid;
    _personal = Repo(uid);
    _repo = _personal;
    _spaces = SpaceRepo(uid, widget.user.email ?? '');
    _hub = AlarmHub(uid, _personal, _spaces);
    AlarmService.requestAll();
    _hub.start();
  }

  @override
  void dispose() {
    _hub.dispose();
    super.dispose();
  }

  void _select(String? id, String name) {
    setState(() {
      _spaceId = id;
      _spaceName = name;
      _repo = id == null ? _personal : Repo(widget.user.uid, spaceId: id);
    });
  }

  void _openSpaces() {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => SpacesScreen(
                  user: widget.user,
                  spaces: _spaces,
                  personal: _personal,
                  currentId: _spaceId,
                  onSelect: _select,
                )));
  }

  @override
  Widget build(BuildContext context) {
    final pages = IndexedStack(index: _i, children: [
      HomeScreen(
          key: ValueKey('home_$_spaceId'),
          user: widget.user,
          repo: _repo,
          spaceName: _spaceName,
          onSpaces: _openSpaces),
      NotesScreen(
          key: ValueKey('notes_$_spaceId'),
          repo: _repo,
          spaceName: _spaceName,
          onSpaces: _openSpaces),
    ]);
    final wide = MediaQuery.of(context).size.width >= 720;
    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: _i,
            labelType: NavigationRailLabelType.all,
            onDestinationSelected: (v) => setState(() => _i = v),
            destinations: const [
              NavigationRailDestination(
                  icon: Icon(Icons.alarm_outlined),
                  selectedIcon: Icon(Icons.alarm),
                  label: Text('Nhắc việc')),
              NavigationRailDestination(
                  icon: Icon(Icons.sticky_note_2_outlined),
                  selectedIcon: Icon(Icons.sticky_note_2),
                  label: Text('Ghi chú')),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: pages),
        ]),
      );
    }
    return Scaffold(
      body: pages,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.alarm_outlined), selectedIcon: Icon(Icons.alarm), label: 'Nhắc việc'),
          NavigationDestination(
              icon: Icon(Icons.sticky_note_2_outlined),
              selectedIcon: Icon(Icons.sticky_note_2),
              label: 'Ghi chú'),
        ],
      ),
    );
  }
}
