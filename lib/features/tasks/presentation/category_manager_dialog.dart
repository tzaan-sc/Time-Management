import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../shared/widgets/undo_snackbar.dart';
import '../data/category_repository.dart';
import 'tasks_providers.dart';

Future<void> showCategoryManagerDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _CategoryManagerDialog(),
  );
}

class _CategoryManagerDialog extends ConsumerStatefulWidget {
  const _CategoryManagerDialog();

  @override
  ConsumerState<_CategoryManagerDialog> createState() =>
      _CategoryManagerDialogState();
}

class _CategoryManagerDialogState
    extends ConsumerState<_CategoryManagerDialog> {
  final _nameController = TextEditingController();
  String _selectedColor = categoryColorPalette.first;
  String _selectedIcon = categoryIcons.keys.first;
  String? _editingId;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _startEdit(Category category) {
    setState(() {
      _editingId = category.id;
      _nameController.text = category.name;
      _selectedColor = category.colorHex;
      _selectedIcon = category.iconName;
    });
  }

  void _resetForm() {
    setState(() {
      _editingId = null;
      _nameController.clear();
      _selectedColor = categoryColorPalette.first;
      _selectedIcon = categoryIcons.keys.first;
    });
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final repo = ref.read(categoryRepositoryProvider);
    if (_editingId == null) {
      await repo.createCategory(
        name: name,
        colorHex: _selectedColor,
        iconName: _selectedIcon,
      );
    } else {
      await repo.updateCategory(
        id: _editingId!,
        name: name,
        colorHex: _selectedColor,
        iconName: _selectedIcon,
      );
    }
    if (mounted) _resetForm();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];

    return AlertDialog(
      title: const Text('Nhóm công việc.'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final c = categories[index];
                    final color = parseHexColor(c.colorHex);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: color.withValues(alpha: 0.16),
                        child: Icon(
                          resolveCategoryIcon(c.iconName),
                          size: 16,
                          color: color,
                        ),
                      ),
                      title: Text(c.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Sửa',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _startEdit(c),
                          ),
                          IconButton(
                            tooltip: 'Xóa',
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () async {
                              await ref
                                  .read(categoryRepositoryProvider)
                                  .softDeleteCategory(c.id);
                              if (context.mounted) {
                                showUndoSnackBar(
                                  context,
                                  message: 'Đã xóa "${c.name}"',
                                  onUndo: () => ref
                                      .read(categoryRepositoryProvider)
                                      .restoreCategory(c.id),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 24),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: _editingId == null
                      ? 'Tên nhóm mới'
                      : 'Sửa tên nhóm',
                ),
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hex in categoryColorPalette)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedColor = hex),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: parseHexColor(hex),
                          shape: BoxShape.circle,
                          border: _selectedColor == hex
                              ? Border.all(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  width: 2.5,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final entry in categoryIcons.entries)
                    IconButton(
                      iconSize: 20,
                      isSelected: _selectedIcon == entry.key,
                      icon: Icon(entry.value),
                      onPressed: () =>
                          setState(() => _selectedIcon = entry.key),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (_editingId != null)
          TextButton(onPressed: _resetForm, child: const Text('Hủy sửa')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(_editingId == null ? 'Thêm' : 'Lưu'),
        ),
      ],
    );
  }
}
