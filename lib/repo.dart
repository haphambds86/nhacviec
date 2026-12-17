import 'package:cloud_firestore/cloud_firestore.dart';
import 'models.dart';

class Repo {
  final String uid;
  Repo(this.uid);

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('reminders');

  Stream<List<Reminder>> watch() => _col
      .orderBy('order')
      .snapshots()
      .map((s) => s.docs.map(Reminder.fromDoc).toList());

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
}
