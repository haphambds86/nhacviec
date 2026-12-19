import 'dart:async';

import 'alarm_service.dart';
import 'models.dart';
import 'repo.dart';

/// Gom nhac viec + ghi chu cua danh sach ca nhan va moi danh sach chung (chua tat chuong)
/// roi lap lich chuong mot lan cho ca may.
class AlarmHub {
  final String uid;
  final Repo personal;
  final SpaceRepo spaces;
  AlarmHub(this.uid, this.personal, this.spaces);

  StreamSubscription? _pRem, _pNote, _muted, _spacesSub;
  final Map<String, List<StreamSubscription>> _spaceSubs = {};
  final Map<String, List<Reminder>> _rem = {};
  final Map<String, List<Note>> _notes = {};
  Set<String> _mutedIds = {};
  Set<String> _spaceIds = {};
  bool _mutedLoaded = false;
  bool _spacesLoaded = false;
  Timer? _debounce;

  void start() {
    _pRem = personal.watch().listen((l) {
      _rem['me'] = l;
      _resync();
    }, onError: (_) {});
    _pNote = personal.watchNotes().listen((l) {
      _notes['me'] = l;
      _resync();
    }, onError: (_) {});
    _muted = personal.watchMutedSpaces().listen((m) {
      _mutedIds = m;
      _mutedLoaded = true;
      _applySpaces();
    }, onError: (_) {
      _mutedLoaded = true;
      _applySpaces();
    });
    _spacesSub = spaces.watchMine().listen((list) {
      _spaceIds = {for (final s in list) s.id};
      _spacesLoaded = true;
      _applySpaces();
    }, onError: (_) {
      // Chua cap nhat luat bao mat: van cho chuong ca nhan hoat dong.
      _spaceIds = {};
      _spacesLoaded = true;
      _applySpaces();
    });
  }

  void _applySpaces() {
    if (!_mutedLoaded || !_spacesLoaded) return;
    final want = _spaceIds.difference(_mutedIds);
    for (final id in _spaceSubs.keys.toList()) {
      if (!want.contains(id)) {
        for (final s in _spaceSubs.remove(id)!) {
          s.cancel();
        }
        _rem.remove(id);
        _notes.remove(id);
      }
    }
    for (final id in want) {
      if (_spaceSubs.containsKey(id)) continue;
      final r = Repo(uid, spaceId: id);
      _spaceSubs[id] = [
        r.watch().listen((l) {
          _rem[id] = l;
          _resync();
        }, onError: (_) {
          _rem[id] = [];
          _resync();
        }),
        r.watchNotes().listen((l) {
          _notes[id] = l;
          _resync();
        }, onError: (_) {
          _notes[id] = [];
          _resync();
        }),
      ];
    }
    _resync();
  }

  bool get _ready {
    if (!_mutedLoaded || !_spacesLoaded) return false;
    if (!_rem.containsKey('me') || !_notes.containsKey('me')) return false;
    for (final id in _spaceSubs.keys) {
      if (!_rem.containsKey(id) || !_notes.containsKey(id)) return false;
    }
    return true;
  }

  void _resync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!_ready) return;
      final rems = [for (final e in _rem.values) ...e];
      final notes = {
        for (final e in _notes.values)
          for (final n in e)
            if (!n.deleted) n.id: n
      };
      AlarmService.sync(rems, notes);
    });
  }

  void dispose() {
    _debounce?.cancel();
    _pRem?.cancel();
    _pNote?.cancel();
    _muted?.cancel();
    _spacesSub?.cancel();
    for (final l in _spaceSubs.values) {
      for (final s in l) {
        s.cancel();
      }
    }
  }
}
