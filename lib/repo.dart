import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'models.dart';
import 'recurrence.dart';

class Repo {
  final String uid;
  Repo(this.uid);

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('reminders');

  Stream<List<Reminder>> watch() => _col
      .orderBy('order')
      .snapshots()
      .map((s) => s.docs.map(Reminder.fromDoc).toList());

  Future<List<Reminder>> getAll() async {
    final s = await _col.orderBy('order').get();
    return s.docs.map(Reminder.fromDoc).toList();
  }

  String newId() => _col.doc().id;

  Future<void> save(Reminder r) => _col.doc(r.id).set(r.toMap());

  Future<void> setEnabled(Reminder r, bool v) => _col.doc(r.id).update({'enabled': v});

  Future<void> delete(Reminder r) => _col.doc(r.id).delete();

  /// Doi cho 2 muc ke nhau.
  Future<void> swap(Reminder a, Reminder b) {
    final batch = FirebaseFirestore.instance.batch();
    batch.update(_col.doc(a.id), {'order': b.order});
    batch.update(_col.doc(b.id), {'order': a.order});
    return batch.commit();
  }

  void _writeSchedules(DocumentReference<Map<String, dynamic>> ref, List<Schedule> list) {
    // Khong await: khi mat mang, ghi duoc luu tam va tu dong dong bo sau.
    unawaited(ref.update({
      'schedules': list.map((s) => s.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }).then((_) {}, onError: (Object _) {}));
  }

  /// Danh dau mot lan nhac cu the (tu man hinh chuong) la da xong.
  Future<void> markDoneOccurrence(String rid, String sid, String dateStr) async {
    final ref = _col.doc(rid);
    final snap = await ref.get();
    if (!snap.exists) return;
    final r = Reminder.fromDoc(snap);
    for (final s in r.schedules) {
      if (s.id == sid && (s.doneDate == null || s.doneDate!.compareTo(dateStr) < 0)) {
        s.doneDate = dateStr;
      }
    }
    _writeSchedules(ref, r.schedules);
  }

  /// Nut "Da xong" tren the: viec mot lan -> xong han; viec lap lai -> sang lan ke tiep.
  void markReminderDone(Reminder r) {
    final f = DateFormat('yyyy-MM-dd');
    for (final s in r.schedules) {
      final d = nextUndoneDate(s);
      if (d != null) s.doneDate = f.format(d);
    }
    _writeSchedules(_col.doc(r.id), r.schedules);
  }

  void reopen(Reminder r) {
    for (final s in r.schedules) {
      s.doneDate = null;
    }
    _writeSchedules(_col.doc(r.id), r.schedules);
  }

  Future<void> importMany(List<Reminder> list) async {
    final batch = FirebaseFirestore.instance.batch();
    for (final r in list) {
      batch.set(_col.doc(r.id), r.toMap());
    }
    await batch.commit();
  }
}
