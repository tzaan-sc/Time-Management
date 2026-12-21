import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/theme/cozy_palette.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/stamp_button.dart';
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
    final p = context.cozy;
    final scheme = Theme.of(context).colorScheme;
    final priority = TaskPriority.fromValue(task.priority);
    final isDone = task.status == TaskStatus.completed.value;
    final isOverdue = TaskRepository.isOverdue(task, nowLocal);

    return BentoCard(
      radius: CozyRadii.card,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      color: isDone ? p.paper : p.card,
      onTap: onEdit,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: isDone,
            activeColor: p.nav,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            side: BorderSide(
              color: priority == TaskPriority.none
                  ? p.inkMuted
                  : priority.color(scheme),
              width: 2,
            ),
            onChanged: (_) => onToggleComplete(),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    color: isDone ? p.inkMuted : p.ink,
                  ),
                ),
                if ((task.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    task.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.inkMuted,
                    ),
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
                        color: p.inkMuted,
                      ),
                    if (task.dueDate != null)
                      _MetaChip(
                        icon: Icons.event_outlined,
                        label:
                            'Hạn ${AppDateUtils.formatShortDate(AppDateUtils.fromEpochMsLocal(task.dueDate!))}',
                        color: isOverdue ? p.danger : p.inkMuted,
                      ),
                    if (task.scheduledStart != null)
                      _MetaChip(
                        icon: Icons.schedule_rounded,
                        label: AppDateUtils.formatTimeOfDay(
                          AppDateUtils.fromEpochMsLocal(task.scheduledStart!),
                        ),
                        color: p.nav,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (onStartTimer != null && !isDone)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: StampIconButton(
                size: 34,
                tooltip: 'Tập trung việc này',
                backgroundColor: p.pastelHoney,
                iconColor: p.ink,
                icon: Icons.play_arrow_rounded,
                onPressed: onStartTimer,
              ),
            ),
          IconButton(
            tooltip: 'Xóa việc',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.delete_outline, color: p.inkMuted, size: 20),
            onPressed: onDelete,
          ),
        ],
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
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(CozyRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
