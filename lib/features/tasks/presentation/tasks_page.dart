import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/cozy_palette.dart';
import '../../../core/utils/clock.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/mochi_mascot.dart';
import '../../../shared/widgets/stamp_button.dart';
import '../../../shared/widgets/undo_snackbar.dart';
import '../data/task_repository.dart';
import 'category_manager_dialog.dart';
import 'task_card.dart';
import 'task_form_dialog.dart';
import 'tasks_providers.dart';

class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key});

  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> {
  final _quickAddController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _showFilters = false;

  @override
  void dispose() {
    _quickAddController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd() async {
    final title = _quickAddController.text.trim();
    if (title.isEmpty) return;

    final filter = ref.read(taskFilterProvider);
    final nowLocal = ref.read(clockProvider).nowLocal();
    int? dueMs;
    TaskStatus status = TaskStatus.inbox;
    if (filter.view == TaskView.today) {
      dueMs = DateTime(
        nowLocal.year,
        nowLocal.month,
        nowLocal.day,
        23,
        59,
      ).toUtc().millisecondsSinceEpoch;
      status = TaskStatus.todo;
    }

    await ref
        .read(taskRepositoryProvider)
        .createTask(
          title: title,
          categoryId: filter.categoryId,
          priority: filter.priority ?? TaskPriority.none,
          status: status,
          dueDate: dueMs,
        );
    _quickAddController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final filter = ref.watch(taskFilterProvider);
    final filterNotifier = ref.read(taskFilterProvider.notifier);
    final counts = ref.watch(taskViewCountsProvider);
    final tasks = ref.watch(filteredTasksProvider);
    final overdue = ref.watch(overdueTasksProvider);
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final categoryMap = ref.watch(categoryMapProvider);
    final nowLocal = ref.watch(clockProvider).nowLocal();
    final repo = ref.read(taskRepositoryProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    final activeFilterCount =
        (filter.categoryId != null ? 1 : 0) + (filter.priority != null ? 1 : 0);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _searchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            showTaskFormDialog(context),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Việc cần làm.'),
            actions: [
              StampIconButton(
                size: 38,
                tooltip: 'Quản lý nhóm việc',
                icon: Icons.label_outline_rounded,
                onPressed: () => showCategoryManagerDialog(context),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: isWide
                    ? StampButton(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        onPressed: () => showTaskFormDialog(context),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, size: 18),
                            SizedBox(width: 4),
                            Text('Thêm chi tiết'),
                          ],
                        ),
                      )
                    : StampIconButton(
                        size: 38,
                        tooltip: 'Thêm việc chi tiết',
                        backgroundColor: p.nav,
                        iconColor: p.navOn,
                        icon: Icons.add_rounded,
                        onPressed: () => showTaskFormDialog(context),
                      ),
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick capture bar
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _quickAddController,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.add_task_rounded),
                          hintText: filter.view == TaskView.today
                              ? 'Ghi nhanh cho Hôm nay...'
                              : 'Ghi nhanh vào Hộp đến...',
                        ),
                        onSubmitted: (_) => _submitQuickAdd(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StampButton(
                      backgroundColor: p.accent,
                      foregroundColor: const Color(0xFF2B220B),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      onPressed: _submitQuickAdd,
                      child: const Text('Thêm'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Overdue rollover banner (gentle, anti-guilt)
                if (overdue.isNotEmpty) ...[
                  BentoCard(
                    color: p.pastelPeach,
                    radius: CozyRadii.card,
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.history_rounded, color: p.danger),
                            const SizedBox(width: 6),
                            Text(
                              'Có ${overdue.length} việc quá hạn — xử lý gọn nha:',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: p.ink,
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            StampButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              onPressed: () => repo.rescheduleOverdueToToday(
                                overdue.map((t) => t.id),
                              ),
                              child: const Text('Dời hôm nay'),
                            ),
                            StampButton(
                              backgroundColor: p.card,
                              foregroundColor: p.ink,
                              borderColor: p.border,
                              shadowColor: p.shadowHard,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              onPressed: () => repo.moveOverdueToInbox(
                                overdue.map((t) => t.id),
                              ),
                              child: const Text('Về Hộp đến'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // View tabs
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final view in TaskView.values) ...[
                        ChoiceChip(
                          label: Text('${view.label} (${counts[view] ?? 0})'),
                          selected: filter.view == view,
                          onSelected: (_) => filterNotifier.setView(view),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Search + collapsible filters on mobile
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        focusNode: _searchFocus,
                        decoration: const InputDecoration(
                          isDense: true,
                          prefixIcon: Icon(Icons.search_rounded, size: 18),
                          hintText: 'Tìm việc...',
                        ),
                        onChanged: filterNotifier.setQuery,
                      ),
                    ),
                    if (!isWide) ...[
                      const SizedBox(width: 8),
                      StampIconButton(
                        size: 42,
                        tooltip: 'Lọc & sắp xếp',
                        backgroundColor: (_showFilters || activeFilterCount > 0)
                            ? p.pastelHoney
                            : p.card,
                        icon: Icons.tune_rounded,
                        onPressed: () =>
                            setState(() => _showFilters = !_showFilters),
                      ),
                    ],
                  ],
                ),
                if (isWide || _showFilters) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 168,
                        child: DropdownButtonFormField<String?>(
                          isExpanded: true,
                          initialValue:
                              categories.any((c) => c.id == filter.categoryId)
                              ? filter.categoryId
                              : null,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Nhóm việc',
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                'Tất cả',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            for (final c in categories)
                              DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(
                                  c.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setCategory,
                        ),
                      ),
                      SizedBox(
                        width: 155,
                        child: DropdownButtonFormField<TaskPriority?>(
                          isExpanded: true,
                          initialValue: filter.priority,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Ưu tiên',
                          ),
                          items: [
                            const DropdownMenuItem<TaskPriority?>(
                              value: null,
                              child: Text(
                                'Tất cả',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            for (final pr in TaskPriority.values)
                              DropdownMenuItem<TaskPriority?>(
                                value: pr,
                                child: Text(
                                  pr.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setPriority,
                        ),
                      ),
                      SizedBox(
                        width: 165,
                        child: DropdownButtonFormField<TaskSort>(
                          isExpanded: true,
                          initialValue: filter.sort,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Sắp xếp',
                          ),
                          items: [
                            for (final s in TaskSort.values)
                              DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) filterNotifier.setSort(v);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),

                Expanded(
                  child: tasks.isEmpty
                      ? EmptyState(
                          icon: Icons.inbox_outlined,
                          mood: MochiMood.peek,
                          title: 'Chưa có gì ở "${filter.view.label}"',
                          subtitle: 'Gõ một việc nhỏ vào ô phía trên rồi bấm Thêm nhé!',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.only(bottom: 76),
                          itemCount: tasks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                            return TaskCard(
                              task: task,
                              nowLocal: nowLocal,
                              category: task.categoryId != null
                                  ? categoryMap[task.categoryId]
                                  : null,
                              onToggleComplete: () async {
                                final prev = await repo.toggleTaskCompletion(
                                  task.id,
                                );
                                if (context.mounted && prev != null) {
                                  final markedDone =
                                      prev.status != TaskStatus.completed.value;
                                  showUndoSnackBar(
                                    context,
                                    message: markedDone
                                        ? 'Xong "${task.title}" rồi!'
                                        : 'Đã mở lại "${task.title}"',
                                    onUndo: () =>
                                        repo.restoreTaskSnapshot(prev),
                                  );
                                }
                              },
                              onEdit: () =>
                                  showTaskFormDialog(context, existing: task),
                              onDelete: () async {
                                await repo.softDeleteTask(task.id);
                                if (context.mounted) {
                                  showUndoSnackBar(
                                    context,
                                    message: 'Đã xóa "${task.title}"',
                                    onUndo: () => repo.restoreTask(task.id),
                                  );
                                }
                              },
                              onStartTimer: () =>
                                  context.go('/timer?taskId=${task.id}'),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
