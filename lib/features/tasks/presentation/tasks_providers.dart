import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';
import '../data/category_repository.dart';
import '../data/task_repository.dart';

class TaskFilterState {
  const TaskFilterState({
    this.view = TaskView.inbox,
    this.query = '',
    this.categoryId,
    this.priority,
    this.sort = TaskSort.smart,
  });

  final TaskView view;
  final String query;
  final String? categoryId;
  final TaskPriority? priority;
  final TaskSort sort;

  TaskFilterState copyWith({
    TaskView? view,
    String? query,
    NullablePatch<String> categoryId = const NullablePatch.absent(),
    NullablePatch<TaskPriority> priority = const NullablePatch.absent(),
    TaskSort? sort,
  }) {
    return TaskFilterState(
      view: view ?? this.view,
      query: query ?? this.query,
      categoryId: categoryId.hasValue ? categoryId.value : this.categoryId,
      priority: priority.hasValue ? priority.value : this.priority,
      sort: sort ?? this.sort,
    );
  }
}

class TaskFilterNotifier extends Notifier<TaskFilterState> {
  @override
  TaskFilterState build() => const TaskFilterState();

  void setView(TaskView view) => state = state.copyWith(view: view);
  void setQuery(String query) => state = state.copyWith(query: query);
  void setCategory(String? id) =>
      state = state.copyWith(categoryId: NullablePatch.value(id));
  void setPriority(TaskPriority? p) =>
      state = state.copyWith(priority: NullablePatch.value(p));
  void setSort(TaskSort sort) => state = state.copyWith(sort: sort);
  void resetFilters() =>
      state = TaskFilterState(view: state.view, sort: state.sort);
}

final taskFilterProvider =
    NotifierProvider<TaskFilterNotifier, TaskFilterState>(
      TaskFilterNotifier.new,
    );

final categoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategories();
});

final categoryMapProvider = Provider<Map<String, Category>>((ref) {
  final list = ref.watch(categoriesStreamProvider).value ?? const [];
  return {for (final c in list) c.id: c};
});

final tasksStreamProvider = StreamProvider<List<Task>>((ref) {
  return ref.watch(taskRepositoryProvider).watchAllActiveTasks();
});

final overdueTasksProvider = Provider<List<Task>>((ref) {
  final tasks = ref.watch(tasksStreamProvider).value ?? const [];
  final nowLocal = ref.watch(clockProvider).nowLocal();
  return tasks.where((t) => TaskRepository.isOverdue(t, nowLocal)).toList();
});

final todayTasksProvider = Provider<List<Task>>((ref) {
  final tasks = ref.watch(tasksStreamProvider).value ?? const [];
  final nowLocal = ref.watch(clockProvider).nowLocal();
  return tasks.where((t) => TaskRepository.isForToday(t, nowLocal)).toList();
});

final inboxTasksProvider = Provider<List<Task>>((ref) {
  final tasks = ref.watch(tasksStreamProvider).value ?? const [];
  return tasks.where(TaskRepository.isInbox).toList();
});

final taskViewCountsProvider = Provider<Map<TaskView, int>>((ref) {
  final tasks = ref.watch(tasksStreamProvider).value ?? const [];
  final nowLocal = ref.watch(clockProvider).nowLocal();
  return {
    TaskView.inbox: tasks.where(TaskRepository.isInbox).length,
    TaskView.today: tasks
        .where((t) => TaskRepository.isForToday(t, nowLocal))
        .length,
    TaskView.upcoming: tasks
        .where((t) => TaskRepository.isUpcoming(t, nowLocal))
        .length,
    TaskView.all: tasks.where((t) => !TaskRepository.isClosed(t)).length,
    TaskView.completed: tasks
        .where((t) => t.status == TaskStatus.completed.value)
        .length,
  };
});

final filteredTasksProvider = Provider<List<Task>>((ref) {
  final tasks = ref.watch(tasksStreamProvider).value ?? const [];
  final filter = ref.watch(taskFilterProvider);
  final nowLocal = ref.watch(clockProvider).nowLocal();
  final q = filter.query.trim().toLowerCase();

  final filtered = tasks.where((t) {
    final matchesView = switch (filter.view) {
      TaskView.inbox => TaskRepository.isInbox(t),
      TaskView.today => TaskRepository.isForToday(t, nowLocal),
      TaskView.upcoming => TaskRepository.isUpcoming(t, nowLocal),
      TaskView.all => !TaskRepository.isClosed(t),
      TaskView.completed => t.status == TaskStatus.completed.value,
    };
    if (!matchesView) return false;
    if (filter.categoryId != null && t.categoryId != filter.categoryId) {
      return false;
    }
    if (filter.priority != null && t.priority != filter.priority!.value) {
      return false;
    }
    if (q.isNotEmpty) {
      final inTitle = t.title.toLowerCase().contains(q);
      final inDesc = (t.description ?? '').toLowerCase().contains(q);
      if (!inTitle && !inDesc) return false;
    }
    return true;
  }).toList();

  filtered.sort((a, b) {
    switch (filter.sort) {
      case TaskSort.priority:
        final pDiff = TaskPriority.fromValue(b.priority).rank
            .compareTo(TaskPriority.fromValue(a.priority).rank);
        if (pDiff != 0) return pDiff;
        return b.createdAt.compareTo(a.createdAt);
      case TaskSort.dueDate:
        final da = a.dueDate ?? 1 << 62;
        final db = b.dueDate ?? 1 << 62;
        if (da != db) return da.compareTo(db);
        return TaskPriority.fromValue(b.priority).rank
            .compareTo(TaskPriority.fromValue(a.priority).rank);
      case TaskSort.manual:
        return a.sortOrder.compareTo(b.sortOrder);
      case TaskSort.smart:
        final aDone = TaskRepository.isClosed(a) ? 1 : 0;
        final bDone = TaskRepository.isClosed(b) ? 1 : 0;
        if (aDone != bDone) return aDone.compareTo(bDone);
        final aSched = a.scheduledStart ?? 1 << 62;
        final bSched = b.scheduledStart ?? 1 << 62;
        if (aSched != bSched) return aSched.compareTo(bSched);
        final pDiff = TaskPriority.fromValue(b.priority).rank
            .compareTo(TaskPriority.fromValue(a.priority).rank);
        if (pDiff != 0) return pDiff;
        return b.createdAt.compareTo(a.createdAt);
    }
  });

  return filtered;
});
