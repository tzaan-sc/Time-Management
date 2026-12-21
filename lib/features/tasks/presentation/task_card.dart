import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/utils/date_utils.dart';
import '../data/task_repository.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.nowLocal,
    this.category,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
    this.onStartTimer,
  });

  final Task task;
  final DateTime nowLocal;
  final Category? category;
  final VoidCallback onToggleComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onStartTimer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final priority = TaskPriority.fromValue(task.priority);
    final isDone = task.status == TaskStatus.completed.value;
    final isOverdue = TaskRepository.isOverdue(task, nowLocal);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Checkbox(
                  value: isDone,
                  activeColor: scheme.primary,
                  side: BorderSide(
                    color: priority == TaskPriority.none
                        ? scheme.outline
                        : priority.color(scheme),
                    width: 2,
                  ),
                  onChanged: (_) => onToggleComplete(),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        color: isDone
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                    if ((task.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (category != null)
                          _MetaChip(
                            icon: resolveCategoryIcon(category!.iconName),
                            label: category!.name,
                            color: parseHexColor(category!.colorHex),
                          ),
                        if (priority != TaskPriority.none)
                          _MetaChip(
                            icon: Icons.flag_rounded,
                            label: priority.label,
                            color: priority.color(scheme),
                          ),
                        if (task.estimatedSeconds != null)
                          _MetaChip(
                            icon: Icons.hourglass_bottom_rounded,
                            label: AppDateUtils.formatDuration(
                              task.estimatedSeconds!,
                            ),
                            color: scheme.onSurfaceVariant,
                          ),
                        if (task.dueDate != null)
                          _MetaChip(
                            icon: Icons.event_outlined,
                            label: AppDateUtils.formatShortDate(
                              AppDateUtils.fromEpochMsLocal(task.dueDate!),
                            ),
                            color: isOverdue
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        if (task.scheduledStart != null)
                          _MetaChip(
                            icon: Icons.schedule_rounded,
                            label: AppDateUtils.formatTimeOfDay(
                              AppDateUtils.fromEpochMsLocal(
                                task.scheduledStart!,
                              ),
                            ),
                            color: scheme.primary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onStartTimer != null && !isDone)
                IconButton(
                  tooltip: 'Focus on this task',
                  icon: Icon(
                    Icons.play_circle_outline_rounded,
                    color: scheme.primary,
                  ),
                  onPressed: onStartTimer,
                ),
              IconButton(
                tooltip: 'Delete task',
                icon: Icon(Icons.delete_outline, color: scheme.outline),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
