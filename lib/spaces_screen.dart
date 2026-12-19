import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'catalog.dart';
import 'models.dart';
import 'press.dart';
import 'repo.dart';

/// Quan ly danh sach chung: xem, chuyen, tao, moi, chap nhan, roi, xoa.
class SpacesScreen extends StatefulWidget {
  final User user;
  final SpaceRepo spaces;
  final Repo personal;
  final String? currentId;
  final void Function(String? id, String name) onSelect;
  const SpacesScreen({
    super.key,
    required this.user,
    required this.spaces,
    required this.personal,
    required this.currentId,
    required this.onSelect,
  });

  @override
  State<SpacesScreen> createState() => _SpacesScreenState();
}

class _SpacesScreenState extends State<SpacesScreen> {
  Set<String> _muted = {};

  @override
  void initState() {
    super.initState();
    widget.personal.watchMutedSpaces().listen((m) {
      if (mounted) setState(() => _muted = m);
    }, onError: (_) {});
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<bool> _confirm(String title, String body, String ok) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          PressScale(child: TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy'))),
          PressScale(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok))),
        ],
      ),
    );
    return r == true;
  }

  Future<String?> _askText(String title, String label, {String? hint, TextInputType? type}) async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: type,
            decoration: InputDecoration(labelText: label, hintText: hint)),
        actions: [
          PressScale(child: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy'))),
          PressScale(child: FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('OK'))),
        ],
      ),
    );
    return (r == null || r.isEmpty) ? null : r;
  }

  Future<void> _create() async {
    final name = await _askText('Tạo danh sách chung', 'Tên danh sách', hint: 'Ví dụ: Gia đình');
    if (name == null) return;
    try {
      final id = await widget.spaces.create(name);
      if (!mounted) return;
      _msg('Đã tạo "$name". Bấm vào danh sách để xem, bấm biểu tượng người để mời thành viên.');
      // Chuyen sang danh sach moi tao
      widget.onSelect(id, name);
      Navigator.pop(context);
    } catch (e) {
      _msg('Không tạo được: $e\nHãy kiểm tra đã cập nhật Luật bảo mật Firestore (xem hướng dẫn).');
    }
  }

  Future<void> _invite(Space s) async {
    final mail = await _askText('Mời thành viên', 'Địa chỉ Gmail', hint: 'ten@gmail.com', type: TextInputType.emailAddress);
    if (mail == null) return;
    if (!mail.contains('@')) {
      _msg('Địa chỉ email không hợp lệ');
      return;
    }
    try {
      await widget.spaces.invite(s, mail);
      _msg('Đã mời $mail. Họ mở app, vào mục Danh sách chung để chấp nhận.');
    } catch (e) {
      _msg('Không mời được: $e');
    }
  }

  void _members(Space s) {
    final isOwner = s.ownerUid == widget.user.uid;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Thành viên "${s.name}"'),
        content: SizedBox(
          width: 360,
          child: ListView(shrinkWrap: true, children: [
            for (final uid in s.members)
              ListTile(
                dense: true,
                leading: Icon(uid == s.ownerUid ? Icons.star : Icons.person_outline),
                title: Text(s.memberEmails[uid] ?? uid),
                subtitle: Text(uid == s.ownerUid ? 'Chủ danh sách' : 'Thành viên'),
                trailing: (isOwner && uid != s.ownerUid)
                    ? PIconButton(
                        tooltip: 'Xóa khỏi danh sách',
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          if (await _confirm('Xóa thành viên?', s.memberEmails[uid] ?? uid, 'Xóa')) {
                            try {
                              await widget.spaces.removeMember(s, uid);
                            } catch (e) {
                              _msg('Lỗi: $e');
                            }
                          }
                        })
                    : null,
              ),
            for (final mail in s.invitedEmails)
              ListTile(
                dense: true,
                leading: const Icon(Icons.hourglass_empty),
                title: Text(mail),
                subtitle: const Text('Đã mời, chờ chấp nhận'),
                trailing: isOwner
                    ? PIconButton(
                        tooltip: 'Hủy lời mời',
                        icon: const Icon(Icons.close),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          try {
                            await widget.spaces.cancelInvite(s, mail);
                          } catch (e) {
                            _msg('Lỗi: $e');
                          }
                        })
                    : null,
              ),
          ]),
        ),
        actions: [PressScale(child: TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')))],
      ),
    );
  }

  Future<void> _leave(Space s) async {
    if (!await _confirm('Rời khỏi "${s.name}"?',
        'Bạn sẽ không còn thấy nhắc việc và ghi chú trong danh sách này. Dữ liệu vẫn còn cho các thành viên khác.', 'Rời khỏi')) {
      return;
    }
    try {
      await widget.spaces.leave(s);
      if (widget.currentId == s.id) widget.onSelect(null, '');
    } catch (e) {
      _msg('Lỗi: $e');
    }
  }

  Future<void> _delete(Space s) async {
    if (!await _confirm('Xóa danh sách "${s.name}"?',
        'Toàn bộ nhắc việc và ghi chú trong danh sách này sẽ bị xóa vĩnh viễn với mọi thành viên.', 'Xóa hẳn')) {
      return;
    }
    try {
      if (widget.currentId == s.id) widget.onSelect(null, '');
      await widget.spaces.deleteSpace(s);
      _msg('Đã xóa danh sách "${s.name}".');
    } catch (e) {
      _msg('Lỗi: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.user.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Danh sách chung')),
      floatingActionButton: PFab(
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Tạo danh sách chung'),
        onPressed: _create,
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: widget.currentId == null ? kPurple : kRed, width: widget.currentId == null ? 2.5 : 1.5)),
          child: ListTile(
            leading: const CircleAvatar(backgroundColor: Color(0xFFEEEDFE), child: Icon(Icons.person, color: kPurple)),
            title: const Text('Của tôi'),
            subtitle: const Text('Danh sách cá nhân, chỉ mình bạn thấy'),
            trailing: widget.currentId == null ? const Icon(Icons.check_circle, color: kPurple) : null,
            onTap: () {
              widget.onSelect(null, '');
              Navigator.pop(context);
            },
          ),
        ),
        StreamBuilder<List<Space>>(
          stream: widget.spaces.watchInvites(),
          builder: (context, snap) {
            final inv = snap.data ?? const <Space>[];
            if (inv.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 16, 4, 4),
                child: Text('Lời mời dành cho bạn', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              for (final s in inv)
                Card(
                  elevation: 0,
                  color: const Color(0xFFFAEEDA),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: kRed, width: 1.5)),
                  child: ListTile(
                    leading: const Icon(Icons.mail_outline, color: Color(0xFF854F0B)),
                    title: Text(s.name, style: const TextStyle(color: Color(0xFF412402))),
                    subtitle: Text(
                        'Từ ${s.memberEmails[s.ownerUid] ?? 'chủ danh sách'}',
                        style: const TextStyle(color: Color(0xFF633806))),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      PIconButton(
                          tooltip: 'Từ chối',
                          icon: const Icon(Icons.close, color: Color(0xFF633806)),
                          onPressed: () async {
                            try {
                              await widget.spaces.decline(s);
                            } catch (e) {
                              _msg('Lỗi: $e');
                            }
                          }),
                      PressScale(
                        child: PressScale(child: FilledButton(
                          onPressed: () async {
                            try {
                              await widget.spaces.accept(s);
                              _msg('Đã tham gia "${s.name}".');
                            } catch (e) {
                              _msg('Lỗi: $e');
                            }
                          },
                          child: const Text('Tham gia'),
                        )),
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 16, 4, 4),
          child: Text('Danh sách chung của bạn', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        StreamBuilder<List<Space>>(
          stream: widget.spaces.watchMine(),
          builder: (context, snap) {
            if (snap.hasError) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                    'Chưa tải được danh sách chung. Hãy kiểm tra đã cập nhật Luật bảo mật Firestore theo hướng dẫn.'),
              );
            }
            final list = snap.data ?? const <Space>[];
            if (snap.connectionState == ConnectionState.waiting && list.isEmpty) {
              return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
            }
            if (list.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Bạn chưa có danh sách chung nào. Bấm "Tạo danh sách chung" để bắt đầu, ví dụ danh sách cho gia đình.'),
              );
            }
            return Column(children: [
              for (final s in list)
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                          color: widget.currentId == s.id ? kPurple : kRed,
                          width: widget.currentId == s.id ? 2.5 : 1.5)),
                  child: Column(children: [
                    ListTile(
                      leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE1F5EE), child: Icon(Icons.groups, color: Color(0xFF0F6E56))),
                      title: Text(s.name),
                      subtitle: Text(
                          '${s.members.length} thành viên${s.ownerUid == uid ? ' · bạn là chủ' : ''}${s.invitedEmails.isEmpty ? '' : ' · ${s.invitedEmails.length} lời mời chờ'}'),
                      trailing: widget.currentId == s.id ? const Icon(Icons.check_circle, color: kPurple) : null,
                      onTap: () {
                        widget.onSelect(s.id, s.name);
                        Navigator.pop(context);
                      },
                    ),
                    SwitchListTile(
                      dense: true,
                      title: const Text('Đổ chuông nhắc việc của danh sách này'),
                      value: !_muted.contains(s.id),
                      onChanged: (v) => widget.personal.setSpaceMuted(s.id, !v),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                      child: Wrap(spacing: 4, children: [
                        PressScale(child: TextButton.icon(
                            onPressed: () => _members(s),
                            icon: const Icon(Icons.people_outline, size: 18),
                            label: const Text('Thành viên'))),
                        if (s.ownerUid == uid)
                          PressScale(child: TextButton.icon(
                              onPressed: () => _invite(s),
                              icon: const Icon(Icons.person_add_alt, size: 18),
                              label: const Text('Mời'))),
                        if (s.ownerUid == uid)
                          PressScale(child: TextButton.icon(
                              onPressed: () => _delete(s),
                              icon: const Icon(Icons.delete_outline, size: 18),
                              label: const Text('Xóa danh sách')))
                        else
                          PressScale(child: TextButton.icon(
                              onPressed: () => _leave(s),
                              icon: const Icon(Icons.logout, size: 18),
                              label: const Text('Rời khỏi'))),
                      ]),
                    ),
                  ]),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
