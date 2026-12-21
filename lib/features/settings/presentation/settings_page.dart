import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/date_utils.dart';
import '../data/backup_service.dart';
import '../data/settings_repository.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  Future<void> _exportAndNotify(
    BuildContext context,
    WidgetRef ref, {
    required String label,
    required String extension,
    required Future<String> Function(BackupService svc) generator,
  }) async {
    try {
      final svc = ref.read(backupServiceProvider);
      final content = await generator(svc);
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final path = await svc.saveExportFile(
        'personal_time_os_${label}_$stamp.$extension',
        content,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Saved $label to $path'),
            action: SnackBarAction(
              label: 'Copy content',
              onPressed: () => Clipboard.setData(ClipboardData(text: content)),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Export failed: $e'),
          ),
        );
      }
    }
  }

  Future<void> _showImportDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import JSON Backup'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Paste the JSON backup content below. Importing replaces current local data in one transaction.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                minLines: 6,
                maxLines: 12,
                decoration: const InputDecoration(
                  hintText: '{"schemaVersion": 1, ...}',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore backup'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final summary = await ref
            .read(backupServiceProvider)
            .importJson(controller.text);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Restored ${summary.categories} categories, ${summary.tasks} tasks, ${summary.timeEntries} sessions.',
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text('Import failed: $e'),
            ),
          );
        }
      }
    }
    controller.dispose();
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all local data?'),
        content: const Text(
          'This removes all tasks, categories, time sessions, and settings. Export a JSON backup first if you want to keep your data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (step1 != true || !context.mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Final confirmation'),
        content: const Text(
          'Delete everything and re-seed default categories?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (step2 == true && context.mounted) {
      await ref.read(appDatabaseProvider).clearAllUserData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('All local data cleared.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs =
        ref.watch(appPreferencesProvider).value ?? const AppPreferences();
    final repo = ref.read(settingsRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _SectionCard(
            title: 'Appearance',
            children: [
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('System'),
                    icon: Icon(Icons.brightness_auto_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_outlined),
                  ),
                ],
                selected: {prefs.themeMode},
                onSelectionChanged: (sel) => repo.setThemeMode(sel.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: 'Focus Timer & Workday',
            children: [
              _DurationSliderTile(
                title: 'Pomodoro focus length',
                valueLabel: '${prefs.pomodoroFocusSec ~/ 60} min',
                value: (prefs.pomodoroFocusSec ~/ 60).toDouble().clamp(5, 90),
                min: 5,
                max: 90,
                divisions: 17,
                onChanged: (v) => repo.setIntSetting(
                  SettingKeys.pomodoroFocusSec,
                  v.round() * 60,
                ),
              ),
              _DurationSliderTile(
                title: 'Short break length',
                valueLabel: '${prefs.shortBreakSec ~/ 60} min',
                value: (prefs.shortBreakSec ~/ 60).toDouble().clamp(1, 30),
                min: 1,
                max: 30,
                divisions: 29,
                onChanged: (v) => repo.setIntSetting(
                  SettingKeys.shortBreakSec,
                  v.round() * 60,
                ),
              ),
              _DurationSliderTile(
                title: 'Daily capacity budget',
                valueLabel: AppDateUtils.formatDuration(prefs.dailyBudgetSec),
                value: (prefs.dailyBudgetSec ~/ 3600).toDouble().clamp(1, 16),
                min: 1,
                max: 16,
                divisions: 15,
                onChanged: (v) => repo.setIntSetting(
                  SettingKeys.dailyBudgetSec,
                  v.round() * 3600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: 'Data & Backup (Local-First)',
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _exportAndNotify(
                      context,
                      ref,
                      label: 'backup',
                      extension: 'json',
                      generator: (s) => s.exportJson(),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Export JSON'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showImportDialog(context, ref),
                    icon: const Icon(Icons.upload_rounded, size: 18),
                    label: const Text('Import JSON'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _exportAndNotify(
                      context,
                      ref,
                      label: 'tasks',
                      extension: 'csv',
                      generator: (s) => s.exportTasksCsv(),
                    ),
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('Tasks CSV'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _exportAndNotify(
                      context,
                      ref,
                      label: 'time_entries',
                      extension: 'csv',
                      generator: (s) => s.exportTimeEntriesCsv(),
                    ),
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                    label: const Text('Sessions CSV'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => _confirmClearAll(context, ref),
                  icon: const Icon(Icons.delete_forever_outlined, size: 18),
                  label: const Text('Clear all local data'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: 'About',
            children: [
              Text(
                '${AppConstants.appName} v${AppConstants.appVersion} (Backup schema v${AppConstants.backupSchemaVersion})',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Offline-first with SQLite/Drift (UUIDv7, UTC timestamps, soft-delete tombstones). '
                'Windows tray, global hotkey, and MSIX toast plugins are scheduled after Visual Studio C++ setup.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _DurationSliderTile extends StatelessWidget {
  const _DurationSliderTile({
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(title)),
            Text(
              valueLabel,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
