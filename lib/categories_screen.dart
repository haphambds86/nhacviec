import 'package:flutter/material.dart';

import 'catalog.dart';
import 'models.dart';
import 'palette_screen.dart';
import 'press.dart';
import 'repo.dart';

class CategoriesScreen extends StatelessWidget {
  final Repo repo;
  const CategoriesScreen({super.key, required this.repo});

  Future<void> _edit(BuildContext context, Category? c, List<Category> all) async {
    Palette pal;
    try {
      pal = await repo.getPalette().timeout(const Duration(seconds: 3));
    } catch (_) {
      pal = defaultPalette();
    }
    if (!context.mounted) return;
    final nameCtl = TextEditingController(text: c?.name ?? '');
    var colorValue = c?.colorValue ?? 0;
    var legacy = c?.color ?? 5;
    var icon = c?.icon ?? 'star';
    String? error;
    final colors = [
      ...pal.colors,
      if (colorValue != 0 && !pal.colors.contains(colorValue)) colorValue,
    ];
    final icons = [
      ...pal.icons,
      if (!pal.icons.contains(icon)) icon,
    ];
    if (colorValue == 0 && c == null) colorValue = colors.isNotEmpty ? colors[5 % colors.length] : 0;
    CatColor current() => catColorOf(Category(id: '', name: '', color: legacy, colorValue: colorValue));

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
                for (final col in colors)
                  GestureDetector(
                    onTap: () => setS(() => colorValue = col),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(col),
                        shape: BoxShape.circle,
                        border: Border.all(color: colorValue == col ? Colors.black87 : Colors.black26, width: colorValue == col ? 3 : 1),
                      ),
                      child: colorValue == col ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              const Text('Icon'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final k in icons)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setS(() => icon = k),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: icon == k ? current().bg : null,
                        border: Border.all(
                            color: icon == k ? current().accent : Colors.grey.shade400,
                            width: icon == k ? 2 : 0.5),
                      ),
                      child: Icon(catIcon(k), color: icon == k ? current().fg : current().accent),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              const Text('Muốn thêm hoặc xóa màu, icon? Vào "Màu sắc và icon" ở góc trên của màn hình Quản lý nhóm.',
                  style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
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
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final name = nameCtl.text.trim();
    if (c == null) {
      final maxOrder = all.isEmpty ? 0.0 : all.map((e) => e.order).reduce((a, b) => a > b ? a : b);
      repo.saveCategory(Category(
          id: repo.newCategoryId(),
          name: name,
          color: legacy,
          colorValue: colorValue,
          icon: icon,
          order: maxOrder + 1));
    } else {
      final oldName = c.name;
      await repo.renameCategory(
          oldName,
          Category(
              id: c.id, name: name, color: legacy, colorValue: colorValue, icon: icon, order: c.order));
    }
  }

  Future<void> _delete(BuildContext context, Category c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa nhóm "${c.name}"?'),
        content: const Text(
            'Các nhắc việc và ghi chú thuộc nhóm này sẽ không bị xóa, chỉ chuyển về "Không phân loại".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xóa nhóm')),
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
          appBar: AppBar(
            title: const Text('Quản lý nhóm'),
            actions: [
              PIconButton(
                tooltip: 'Màu sắc và icon',
                icon: const Icon(Icons.palette_outlined),
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => PaletteScreen(repo: repo))),
              ),
            ],
          ),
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
                              backgroundColor: catColorOf(c).bg,
                              child: Icon(catIcon(c.icon), color: catColorOf(c).fg),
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
