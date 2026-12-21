import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/clock.dart';
import '../../../shared/widgets/empty_state.dart';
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
    final filter = ref.watch(taskFilterProvider);
    final filterNotifier = ref.read(taskFilterProvider.notifier);
    final counts = ref.watch(taskViewCountsProvider);
    final tasks = ref.watch(filteredTasksProvider);
    final overdue = ref.watch(overdueTasksProvider);
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];
    final categoryMap = ref.watch(categoryMapProvider);
    final nowLocal = ref.watch(clockProvider).nowLocal();
    final repo = ref.read(taskRepositoryProvider);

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
            title: const Text('Tasks & Inbox'),
            actions: [
              if (MediaQuery.sizeOf(context).width >= 600) ...[
                TextButton.icon(
                  onPressed: () => showCategoryManagerDialog(context),
                  icon: const Icon(Icons.label_outline_rounded, size: 18),
                  label: const Text('Categories'),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton.icon(
                    onPressed: () => showTaskFormDialog(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New task'),
                  ),
                ),
              ] else ...[
                IconButton(
                  tooltip: 'Categories',
                  icon: const Icon(Icons.label_outline_rounded),
                  onPressed: () => showCategoryManagerDialog(context),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton.filled(
                    tooltip: 'New task',
                    icon: const Icon(Icons.add, size: 20),
                    onPressed: () => showTaskFormDialog(context),
                  ),
                ),
              ],
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick capture bar (Todoist/Akiflow-style)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _quickAddController,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.add_task_rounded),
                          hintText: filter.view == TaskView.today
                              ? 'Quick add to Today (Enter)...'
                              : 'Quick capture to Inbox (Enter)...',
                        ),
                        onSubmitted: (_) => _submitQuickAdd(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: _submitQuickAdd,
                      child: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Overdue rollover banner (anti-guilt UX inspired by Sunsama)
                if (overdue.isNotEmpty) ...[
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer
                        .withValues(alpha: 0.45),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${overdue.length} overdue task${overdue.length == 1 ? '' : 's'} — clear the backlog:',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton.tonal(
                                onPressed: () => repo.rescheduleOverdueToToday(
                                  overdue.map((t) => t.id),
                                ),
                                child: const Text('Move to Today'),
                              ),
                              OutlinedButton(
                                onPressed: () => repo.moveOverdueToInbox(
                                  overdue.map((t) => t.id),
                                ),
                                child: const Text('Send to Inbox'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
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

                // Search, filters, sort
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 240,
                      child: TextField(
                        focusNode: _searchFocus,
                        decoration: const InputDecoration(
                          isDense: true,
                          prefixIcon: Icon(Icons.search_rounded, size: 18),
                          hintText: 'Search tasks (Ctrl+F)',
                        ),
                        onChanged: filterNotifier.setQuery,
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue:
                            categories.any((c) => c.id == filter.categoryId)
                            ? filter.categoryId
                            : null,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Category',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All', overflow: TextOverflow.ellipsis),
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
                      width: 150,
                      child: DropdownButtonFormField<TaskPriority?>(
                        isExpanded: true,
                        initialValue: filter.priority,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Priority',
                        ),
                        items: [
                          const DropdownMenuItem<TaskPriority?>(
                            value: null,
                            child: Text('All', overflow: TextOverflow.ellipsis),
                          ),
                          for (final p in TaskPriority.values)
                            DropdownMenuItem<TaskPriority?>(
                              value: p,
                              child: Text(
                                p.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: filterNotifier.setPriority,
                      ),
                    ),
                    SizedBox(
                      width: 175,
                      child: DropdownButtonFormField<TaskSort>(
                        isExpanded: true,
                        initialValue: filter.sort,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Sort',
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
                const SizedBox(height: 12),

                Expanded(
                  child: tasks.isEmpty
                      ? EmptyState(
                          icon: Icons.inbox_outlined,
                          title: 'Nothing in ${filter.view.label}',
                          subtitle: 'Capture a task above or press Ctrl+N to add full details.',
                        )
                      : ListView.separated(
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
                                        ? 'Completed "${task.title}"'
                                        : 'Reopened "${task.title}"',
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
                                    message: 'Deleted "${task.title}"',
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
