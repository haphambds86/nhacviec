import 'package:flutter/material.dart';
import 'press.dart';

import 'catalog.dart';
import 'models.dart';
import 'repo.dart';

class CategoriesScreen extends StatelessWidget {
  final Repo repo;
  const CategoriesScreen({super.key, required this.repo});

  Future<void> _edit(BuildContext context, Category? c, List<Category> all) async {
    final nameCtl = TextEditingController(text: c?.name ?? '');
    var color = c?.color ?? 5;
    var icon = c?.icon ?? 'star';
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(c == null ? 'Thêm nhóm mới' : 'Sửa nhóm'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(
                controller: nameCtl,
                autofocus: true,
                decoration: InputDecoration(labelText: 'Tên nhóm', errorText: error),
              ),
              const SizedBox(height: 16),
              const Text('Màu'),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < kCatColors.length; i++)
                  GestureDetector(
                    onTap: () => setS(() => color = i),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: kCatColors[i].bg,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: kCatColors[i].fg, width: color == i ? 3 : 1),
                      ),
                      child: color == i ? Icon(Icons.check, size: 16, color: kCatColors[i].fg) : null,
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              const Text('Icon'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in kCatIcons.entries)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setS(() => icon = e.key),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: icon == e.key ? catColor(color).bg : null,
                        border: Border.all(
                            color: icon == e.key ? catColor(color).fg : Colors.grey.shade400,
                            width: icon == e.key ? 2 : 0.5),
                      ),
                      child: Icon(e.value, color: catColor(color).fg),
                    ),
                  ),
              ]),
            ]),
          ),
          actions: [
            PressScale(child: TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy'))),
            PressScale(child: FilledButton(
              onPressed: () {
                final name = nameCtl.text.trim();
                if (name.isEmpty) {
                  setS(() => error = 'Hãy nhập tên nhóm');
                  return;
                }
                final dup = all.any((o) => o.id != c?.id && o.name.toLowerCase() == name.toLowerCase());
                if (dup) {
                  setS(() => error = 'Đã có nhóm tên này');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Lưu'),
            )),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final name = nameCtl.text.trim();
    if (c == null) {
      final maxOrder = all.isEmpty ? 0.0 : all.map((e) => e.order).reduce((a, b) => a > b ? a : b);
      repo.saveCategory(Category(
          id: repo.newCategoryId(), name: name, color: color, icon: icon, order: maxOrder + 1));
    } else {
      final oldName = c.name;
      await repo.renameCategory(
          oldName, Category(id: c.id, name: name, color: color, icon: icon, order: c.order));
    }
  }

  Future<void> _delete(BuildContext context, Category c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa nhóm "${c.name}"?'),
        content: const Text(
            'Các nhắc việc thuộc nhóm này sẽ không bị xóa, chỉ chuyển về "Không phân loại".'),
        actions: [
          PressScale(child: TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy'))),
          PressScale(child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xóa nhóm'))),
        ],
      ),
    );
    if (ok == true) await repo.deleteCategory(c);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Category>>(
      stream: repo.watchCategories(),
      builder: (context, snap) {
        final cats = snap.data ?? const <Category>[];
        return Scaffold(
          appBar: AppBar(title: const Text('Quản lý nhóm')),
          floatingActionButton: PFab(
            icon: const Icon(Icons.add),
            label: const Text('Thêm nhóm'),
            onPressed: () => _edit(context, null, cats),
          ),
          body: !snap.hasData
              ? const Center(child: CircularProgressIndicator())
              : cats.isEmpty
                  ? const Center(child: Text('Chưa có nhóm nào.\nBấm "Thêm nhóm" để tạo.', textAlign: TextAlign.center))
                  : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 88), children: [
                      for (final c in cats)
                        Card(
                          elevation: 0,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: catColor(c.color).bg,
                              child: Icon(catIcon(c.icon), color: catColor(c.color).fg),
                            ),
                            title: Text(c.name),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              PIconButton(
                                  tooltip: 'Sửa',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _edit(context, c, cats)),
                              PIconButton(
                                  tooltip: 'Xóa',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(context, c)),
                            ]),
                          ),
                        ),
                    ]),
        );
      },
    );
  }
}
