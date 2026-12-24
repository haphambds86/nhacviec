import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'catalog.dart';
import 'models.dart';
import 'recurrence.dart';

/// Truy cap du lieu. spaceId == null: danh sach ca nhan (users/uid). Khac null: danh sach chung (spaces/spaceId).
class Repo {
  final String uid;
  final String? spaceId;
  Repo(this.uid, {this.spaceId});

  DocumentReference<Map<String, dynamic>> get _base => spaceId == null
      ? FirebaseFirestore.instance.collection('users').doc(uid)
      : FirebaseFirestore.instance.collection('spaces').doc(spaceId);

  Reminder _rem(DocumentSnapshot<Map<String, dynamic>> d) {
    final r = Reminder.fromDoc(d);
    r.spaceId = spaceId ?? '';
    return r;
  }

  Note _note(DocumentSnapshot<Map<String, dynamic>> d) {
    final n = Note.fromDoc(d);
    n.spaceId = spaceId ?? '';
    return n;
  }

  CollectionReference<Map<String, dynamic>> get _col => _base.collection('reminders');

  // ---------------- Cai dat rieng cua nguoi dung ----------------
  DocumentReference<Map<String, dynamic>> get _personalMeta =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('meta').doc('state');

  /// Cac danh sach chung ma nguoi dung tat chuong tren thiet bi cua minh.
  Stream<Set<String>> watchMutedSpaces() => _personalMeta
      .snapshots()
      .map((d) => Set<String>.from(((d.data()?['mutedSpaces'] ?? []) as List).map((e) => e.toString())));

  Stream<Map<String, dynamic>> watchPrefs() => _personalMeta.snapshots().map((d) => d.data() ?? {});

  void setPref(String key, Object? value) {
    unawaited(_personalMeta.set({key: value}, SetOptions(merge: true)).then((_) {}, onError: (Object _) {}));
  }

  Palette paletteFrom(Map<String, dynamic> prefs) {
    final c = prefs['paletteColors'];
    final i = prefs['paletteIcons'];
    final d = defaultPalette();
    return Palette(
      colors: c is List ? c.map((e) => (e as num).toInt()).toList() : d.colors,
      icons: i is List ? i.map((e) => e.toString()).toList() : d.icons,
      trash: prefs['paletteTrash'] is List
          ? (prefs['paletteTrash'] as List).map((e) => (e as num).toInt()).toList()
          : [],
    );
  }

  Stream<Palette> watchPalette() => watchPrefs().map(paletteFrom);

  Future<Palette> getPalette() async => paletteFrom((await _personalMeta.get()).data() ?? {});

  void setPalette(Palette p) {
    unawaited(_personalMeta
        .set({'paletteColors': p.colors, 'paletteIcons': p.icons, 'paletteTrash': p.trash}, SetOptions(merge: true))
        .then((_) {}, onError: (Object _) {}));
  }

  void _applyOrders(CollectionReference<Map<String, dynamic>> col, Map<String, double> orders) {
    final entries = orders.entries.toList();
    for (var i = 0; i < entries.length; i += 400) {
      final batch = FirebaseFirestore.instance.batch();
      for (final e in entries.skip(i).take(400)) {
        batch.update(col.doc(e.key), {'order': e.value});
      }
      unawaited(batch.commit().then((_) {}, onError: (Object _) {}));
    }
  }

  void setReminderOrders(Map<String, double> orders) => _applyOrders(_col, orders);
  void setNoteOrders(Map<String, double> orders) => _applyOrders(_noteCol, orders);
  void setCategoryOrders(Map<String, double> orders) => _applyOrders(_catCol, orders);

  void setSpaceMuted(String sid, bool muted) {
    unawaited(_personalMeta.set({
      'mutedSpaces': muted ? FieldValue.arrayUnion([sid]) : FieldValue.arrayRemove([sid])
    }, SetOptions(merge: true)).then((_) {}, onError: (Object _) {}));
  }

  Stream<List<Reminder>> watch() => _col
      .orderBy('order')
      .snapshots()
      .map((s) => s.docs.map(_rem).toList());

  Future<List<Reminder>> getAll() async {
    final s = await _col.orderBy('order').get();
    return s.docs.map(_rem).toList();
  }

  String newId() => _col.doc().id;

  // ---------------- Nhom ----------------
  CollectionReference<Map<String, dynamic>> get _catCol =>
      _base.collection('categories');

  DocumentReference<Map<String, dynamic>> get _meta =>
      _base.collection('meta').doc('state');

  Stream<List<Category>> watchCategories() =>
      _catCol.orderBy('order').snapshots().map((s) => s.docs.map(Category.fromDoc).toList());

  Future<List<Category>> getCategories() async {
    final s = await _catCol.orderBy('order').get();
    return s.docs.map(Category.fromDoc).toList();
  }

  String newCategoryId() => _catCol.doc().id;

  /// Lan dau dung: tao 5 nhom mac dinh (chi mot lan, xoa di khong tu tao lai).
  Future<void> ensureCategoriesSeeded() async {
    try {
      final m = await _meta.get();
      if (m.exists && (m.data()?['categoriesSeeded'] == true)) return;
      final batch = FirebaseFirestore.instance.batch();
      for (final c in defaultCategories()) {
        batch.set(_catCol.doc(c.id), c.toMap());
      }
      batch.set(_meta, {'categoriesSeeded': true}, SetOptions(merge: true));
      await batch.commit();
    } catch (_) {
      // mat mang lan dau: se thu lai o lan mo sau
    }
  }

  void saveCategory(Category c) {
    unawaited(_catCol.doc(c.id).set(c.toMap()).then((_) {}, onError: (Object _) {}));
  }

  /// Gan lai nhom cho moi nhac viec dang dung ten [oldName].
  Future<void> _retag(String oldName, String newName) async {
    final q = await _col.where('category', isEqualTo: oldName).get();
    final q2 = await _noteCol.where('category', isEqualTo: oldName).get();
    if (q.docs.isEmpty && q2.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final d in [...q.docs, ...q2.docs]) {
      batch.update(d.reference, {'category': newName});
    }
    unawaited(batch.commit().then((_) {}, onError: (Object _) {}));
  }

  Future<void> renameCategory(String oldName, Category updated) async {
    saveCategory(updated);
    if (oldName != updated.name) await _retag(oldName, updated.name);
  }

  Future<void> deleteCategory(Category c) async {
    await _retag(c.name, '');
    unawaited(_catCol.doc(c.id).delete().then((_) {}, onError: (Object _) {}));
  }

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

  // ---------------- Ghi chu ----------------
  CollectionReference<Map<String, dynamic>> get _noteCol =>
      _base.collection('notes');

  Stream<List<Note>> watchNotes() =>
      _noteCol.orderBy('order').snapshots().map((s) => s.docs.map(_note).toList());

  Future<List<Note>> getNotes() async {
    final s = await _noteCol.orderBy('order').get();
    return s.docs.map(_note).toList();
  }

  String newNoteId() => _noteCol.doc().id;

  void saveNote(Note n) {
    unawaited(_noteCol.doc(n.id).set(n.toMap()).then((_) {}, onError: (Object _) {}));
  }

  Future<void> swapNotes(Note a, Note b) {
    final batch = FirebaseFirestore.instance.batch();
    batch.update(_noteCol.doc(a.id), {'order': b.order});
    batch.update(_noteCol.doc(b.id), {'order': a.order});
    return batch.commit();
  }

  void trashNote(Note n) {
    unawaited(_noteCol
        .doc(n.id)
        .update({'deleted': true, 'deletedAt': DateTime.now().millisecondsSinceEpoch})
        .then((_) {}, onError: (Object _) {}));
  }

  void restoreNote(Note n) {
    unawaited(_noteCol
        .doc(n.id)
        .update({'deleted': false, 'deletedAt': 0}).then((_) {}, onError: (Object _) {}));
  }

  /// Xoa han ghi chu; cac nhac viec gan voi ghi chu nay chi mat lien ket.
  Future<void> deleteNoteForever(Note n) async {
    final q = await _col.where('noteId', isEqualTo: n.id).get();
    final batch = FirebaseFirestore.instance.batch();
    for (final d in q.docs) {
      batch.update(d.reference, {'noteId': ''});
    }
    batch.delete(_noteCol.doc(n.id));
    unawaited(batch.commit().then((_) {}, onError: (Object _) {}));
  }

  /// Don thung rac: xoa ghi chu da vut qua [days] ngay (hoac tat ca neu [all]).
  Future<void> purgeTrash(List<Note> notes, {int days = 30, bool all = false}) async {
    final limit = DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    for (final n in notes) {
      if (n.deleted && (all || (n.deletedAt > 0 && n.deletedAt < limit))) {
        await deleteNoteForever(n);
      }
    }
  }

  void setReminderNote(Reminder r, String noteId) {
    unawaited(_col.doc(r.id).update({'noteId': noteId}).then((_) {}, onError: (Object _) {}));
  }

  Future<void> importNotes(List<Note> list) async {
    final batch = FirebaseFirestore.instance.batch();
    for (final n in list) {
      batch.set(_noteCol.doc(n.id), n.toMap());
    }
    await batch.commit();
  }

  Future<void> importMany(List<Reminder> list) async {
    final batch = FirebaseFirestore.instance.batch();
    for (final r in list) {
      batch.set(_col.doc(r.id), r.toMap());
    }
    await batch.commit();
  }
}


/// Quan ly danh sach chung: tao, moi, chap nhan, roi, xoa.
class SpaceRepo {
  final String uid;
  final String email; // chu thuong
  SpaceRepo(this.uid, String email) : email = email.trim().toLowerCase();

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('spaces');

  Stream<List<Space>> watchMine() => _col
      .where('members', arrayContains: uid)
      .snapshots()
      .map((s) => s.docs.map(Space.fromDoc).toList()..sort((a, b) => a.name.compareTo(b.name)));

  Stream<List<Space>> watchInvites() => email.isEmpty
      ? Stream.value(<Space>[])
      : _col.where('invitedEmails', arrayContains: email).snapshots().map((s) =>
          s.docs.map(Space.fromDoc).where((sp) => !sp.members.contains(uid)).toList());

  Future<String> create(String name) async {
    final ref = _col.doc();
    await ref.set({
      'name': name,
      'ownerUid': uid,
      'members': [uid],
      'memberEmails': {uid: email},
      'invitedEmails': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
    }).timeout(const Duration(seconds: 20));
    await Repo(uid, spaceId: ref.id).ensureCategoriesSeeded();
    return ref.id;
  }

  Future<void> invite(Space s, String addr) =>
      _col.doc(s.id).update({'invitedEmails': FieldValue.arrayUnion([addr.trim().toLowerCase()])});

  Future<void> cancelInvite(Space s, String addr) =>
      _col.doc(s.id).update({'invitedEmails': FieldValue.arrayRemove([addr])});

  Future<void> accept(Space s) => _col.doc(s.id).update({
        'members': FieldValue.arrayUnion([uid]),
        'invitedEmails': FieldValue.arrayRemove([email]),
        'memberEmails.$uid': email,
      });

  Future<void> decline(Space s) =>
      _col.doc(s.id).update({'invitedEmails': FieldValue.arrayRemove([email])});

  Future<void> removeMember(Space s, String memberUid) => _col.doc(s.id).update({
        'members': FieldValue.arrayRemove([memberUid]),
        'memberEmails.$memberUid': FieldValue.delete(),
      });

  Future<void> leave(Space s) => removeMember(s, uid);

  /// Chu so huu xoa ca danh sach chung cung toan bo nhac viec, ghi chu, nhom ben trong.
  Future<void> deleteSpace(Space s) async {
    final base = _col.doc(s.id);
    for (final name in ['reminders', 'notes', 'categories', 'meta']) {
      final q = await base.collection(name).get();
      for (var i = 0; i < q.docs.length; i += 400) {
        final batch = FirebaseFirestore.instance.batch();
        for (final d in q.docs.skip(i).take(400)) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    await base.delete();
  }
}
