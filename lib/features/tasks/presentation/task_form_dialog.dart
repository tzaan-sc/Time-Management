import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';
import '../data/task_repository.dart';
import 'tasks_providers.dart';

Future<void> showTaskFormDialog(
  BuildContext context, {
  Task? existing,
  int? initialScheduledStartMs,
  int? initialScheduledEndMs,
  int? initialDueDateMs,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _TaskFormDialog(
      existing: existing,
      initialScheduledStartMs: initialScheduledStartMs,
      initialScheduledEndMs: initialScheduledEndMs,
      initialDueDateMs: initialDueDateMs,
    ),
  );
}

class _TaskFormDialog extends ConsumerStatefulWidget {
  const _TaskFormDialog({
    this.existing,
    this.initialScheduledStartMs,
    this.initialScheduledEndMs,
    this.initialDueDateMs,
  });

  final Task? existing;
  final int? initialScheduledStartMs;
  final int? initialScheduledEndMs;
  final int? initialDueDateMs;

  @override
  ConsumerState<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends ConsumerState<_TaskFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _estimateController;

  String? _categoryId;
  TaskPriority _priority = TaskPriority.none;
  TaskStatus _status = TaskStatus.inbox;
  DateTime? _dueDate;
  DateTime? _scheduledDate;
  TimeOfDay? _scheduledStartTime;
  int _blockDurationMinutes = 60;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _titleController = TextEditingController(text: t?.title ?? '');
    _descController = TextEditingController(text: t?.description ?? '');
    final estMinutes = t?.estimatedSeconds != null
        ? (t!.estimatedSeconds! ~/ 60)
        : null;
    _estimateController = TextEditingController(
      text: estMinutes?.toString() ?? '',
    );
    _categoryId = t?.categoryId;
    _priority = t != null
        ? TaskPriority.fromValue(t.priority)
        : TaskPriority.none;
    _status = t != null ? TaskStatus.fromValue(t.status) : TaskStatus.inbox;

    final dueMs = t?.dueDate ?? widget.initialDueDateMs;
    if (dueMs != null) _dueDate = AppDateUtils.fromEpochMsLocal(dueMs);

    final startMs = t?.scheduledStart ?? widget.initialScheduledStartMs;
    final endMs = t?.scheduledEnd ?? widget.initialScheduledEndMs;
    if (startMs != null) {
      final startLocal = AppDateUtils.fromEpochMsLocal(startMs);
      _scheduledDate = DateTime(
        startLocal.year,
        startLocal.month,
        startLocal.day,
      );
      _scheduledStartTime = TimeOfDay.fromDateTime(startLocal);
      if (endMs != null && endMs > startMs) {
        _blockDurationMinutes = ((endMs - startMs) ~/ 60000).clamp(15, 720);
      }
      if (t == null && _status == TaskStatus.inbox) {
        _status = TaskStatus.todo;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _estimateController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _pickScheduledBlock() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: _scheduledStartTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (time == null) return;
    setState(() {
      _scheduledDate = date;
      _scheduledStartTime = time;
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final estMins = int.tryParse(_estimateController.text.trim());
    final estimatedSeconds = (estMins != null && estMins > 0)
        ? estMins * 60
        : null;

    final dueMs = _dueDate != null
        ? DateTime(
            _dueDate!.year,
            _dueDate!.month,
            _dueDate!.day,
            23,
            59,
          ).toUtc().millisecondsSinceEpoch
        : null;

    int? schedStartMs;
    int? schedEndMs;
    if (_scheduledDate != null && _scheduledStartTime != null) {
      final startLocal = DateTime(
        _scheduledDate!.year,
        _scheduledDate!.month,
        _scheduledDate!.day,
        _scheduledStartTime!.hour,
        _scheduledStartTime!.minute,
      );
      schedStartMs = startLocal.toUtc().millisecondsSinceEpoch;
      final durationMins = estimatedSeconds != null
          ? (estimatedSeconds ~/ 60).clamp(15, 720)
          : _blockDurationMinutes;
      schedEndMs = startLocal
          .add(Duration(minutes: durationMins))
          .toUtc()
          .millisecondsSinceEpoch;
    }

    try {
      final repo = ref.read(taskRepositoryProvider);
      if (widget.existing == null) {
        await repo.createTask(
          title: _titleController.text,
          description: _descController.text,
          categoryId: _categoryId,
          priority: _priority,
          status: _status,
          estimatedSeconds: estimatedSeconds,
          dueDate: dueMs,
          scheduledStart: schedStartMs,
          scheduledEnd: schedEndMs,
        );
      } else {
        await repo.updateTask(
          id: widget.existing!.id,
          title: _titleController.text,
          description: NullablePatch.value(_descController.text),
          categoryId: NullablePatch.value(_categoryId),
          priority: _priority,
          status: _status,
          estimatedSeconds: NullablePatch.value(estimatedSeconds),
          dueDate: NullablePatch.value(dueMs),
          scheduledStart: NullablePatch.value(schedStartMs),
          scheduledEnd: NullablePatch.value(schedEndMs),
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesStreamProvider).value ?? const [];

    return AlertDialog(
      title: Text(widget.existing == null ? 'Việc mới.' : 'Sửa việc.'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Tên việc',
                    hintText: 'Hôm nay bạn muốn làm gì?',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Hãy nhập tên việc nhé'
                      : null,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú (tùy chọn)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue: categories.any((c) => c.id == _categoryId)
                            ? _categoryId
                            : null,
                        decoration: const InputDecoration(labelText: 'Nhóm'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text(
                              'Không chọn',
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
                        onChanged: (v) => setState(() => _categoryId = v),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<TaskPriority>(
                        isExpanded: true,
                        initialValue: _priority,
                        decoration: const InputDecoration(labelText: 'Ưu tiên'),
                        items: [
                          for (final pr in TaskPriority.values)
                            DropdownMenuItem(
                              value: pr,
                              child: Text(
                                pr.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _priority = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<TaskStatus>(
                        isExpanded: true,
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Trạng thái',
                        ),
                        items: [
                          for (final s in TaskStatus.values)
                            DropdownMenuItem(
                              value: s,
                              child: Text(
                                s.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _estimateController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Ước lượng (phút)',
                          hintText: 'vd: 30',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in [15, 30, 45, 60, 90])
                      ActionChip(
                        label: Text('${m}p'),
                        onPressed: () {
                          _estimateController.text = '$m';
                          setState(() => _blockDurationMinutes = m);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickDueDate,
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        _dueDate == null
                            ? 'Chọn hạn chót'
                            : 'Hạn ${AppDateUtils.formatShortDate(_dueDate!)}',
                      ),
                    ),
                    if (_dueDate != null)
                      IconButton(
                        tooltip: 'Bỏ hạn chót',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _dueDate = null),
                      ),
                    OutlinedButton.icon(
                      onPressed: _pickScheduledBlock,
                      icon: const Icon(Icons.schedule_outlined, size: 18),
                      label: Text(
                        _scheduledDate == null || _scheduledStartTime == null
                            ? 'Đặt giờ trên lịch'
                            : '${AppDateUtils.formatShortDate(_scheduledDate!)} '
                                  '${_scheduledStartTime!.format(context)}',
                      ),
                    ),
                    if (_scheduledDate != null)
                      IconButton(
                        tooltip: 'Bỏ giờ lịch',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _scheduledDate = null;
                          _scheduledStartTime = null;
                        }),
                      ),
                  ],
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.existing == null ? 'Tạo việc' : 'Lưu'),
        ),
      ],
    );
  }
}
