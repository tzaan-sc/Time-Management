import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/cozy_palette.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/mochi_mascot.dart';
import '../../../shared/widgets/stamp_button.dart';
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
            content: Text('Đã lưu $label tại $path'),
            action: SnackBarAction(
              label: 'Sao chép',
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
            content: Text('Xuất file lỗi: $e'),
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
        title: const Text('Khôi phục bản sao lưu.'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Dán nội dung file JSON sao lưu vào ô dưới. Việc khôi phục sẽ thay thế dữ liệu hiện tại trên máy.',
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
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Khôi phục'),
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
                'Đã khôi phục ${summary.categories} nhóm, ${summary.tasks} việc, ${summary.timeEntries} phiên.',
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text('Khôi phục lỗi: $e'),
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
        title: const Text('Xóa toàn bộ dữ liệu?'),
        content: const Text(
          'Mọi công việc, nhóm việc, lịch sử tập trung và cài đặt trên máy sẽ bị xóa. Hãy xuất JSON sao lưu trước nếu muốn giữ lại nhé.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    );
    if (step1 != true || !context.mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận lần cuối.'),
        content: const Text('Xóa sạch tất cả và tạo lại 4 nhóm mặc định?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.cozy.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa tất cả'),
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
            content: Text('Đã làm mới toàn bộ dữ liệu cục bộ.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.cozy;
    final prefs =
        ref.watch(appPreferencesProvider).value ?? const AppPreferences();
    final repo = ref.read(settingsRepositoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt.')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
        children: [
          // 5 Cute Palettes quick switcher
          BentoCard(
            color: p.pastelHoney,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Bảng màu dễ thương.',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in CozyPaletteId.values)
                      () {
                        final preview = CozyPalette.of(id, isDark: isDark);
                        final selected = prefs.paletteId == id;
                        return StampButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          backgroundColor: selected ? preview.nav : p.card,
                          foregroundColor: selected ? preview.navOn : p.ink,
                          borderColor: selected ? preview.nav : p.border,
                          shadowColor: selected
                              ? Color.lerp(preview.nav, Colors.black, 0.3)!
                              : p.shadowHard,
                          onPressed: () => repo.setPalette(id),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: preview.swatch,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected ? Colors.white : p.ink,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(id.label),
                            ],
                          ),
                        );
                      }(),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Chế độ sáng / tối',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: p.inkMuted,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Tự động'),
                      icon: Icon(Icons.brightness_auto_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Sáng'),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Tối'),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                  ],
                  selected: {prefs.themeMode},
                  onSelectionChanged: (sel) => repo.setThemeMode(sel.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          BentoCard(
            color: p.pastelSage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Nhịp tập trung & Mục tiêu.',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 10),
                _DurationSliderTile(
                  title: 'Độ dài 1 phiên Pomodoro',
                  valueLabel: '${prefs.pomodoroFocusSec ~/ 60} phút',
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
                  title: 'Độ dài nghỉ ngắn',
                  valueLabel: '${prefs.shortBreakSec ~/ 60} phút',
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
                  title: 'Mục tiêu giờ / ngày',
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
          ),
          const SizedBox(height: 14),

          BentoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sao lưu & Dữ liệu.',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Mọi dữ liệu nằm an toàn ngay trên máy của bạn (offline-first).',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.inkMuted,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StampButton(
                      onPressed: () => _exportAndNotify(
                        context,
                        ref,
                        label: 'backup',
                        extension: 'json',
                        generator: (s) => s.exportJson(),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.download_rounded, size: 17),
                          SizedBox(width: 5),
                          Text('Xuất JSON'),
                        ],
                      ),
                    ),
                    StampButton(
                      backgroundColor: p.card,
                      foregroundColor: p.ink,
                      borderColor: p.border,
                      shadowColor: p.shadowHard,
                      onPressed: () => _showImportDialog(context, ref),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.upload_rounded, size: 17),
                          SizedBox(width: 5),
                          Text('Khôi phục JSON'),
                        ],
                      ),
                    ),
                    StampButton(
                      backgroundColor: p.pastelSky,
                      foregroundColor: p.ink,
                      borderColor: p.border,
                      shadowColor: p.shadowHard,
                      onPressed: () => _exportAndNotify(
                        context,
                        ref,
                        label: 'tasks',
                        extension: 'csv',
                        generator: (s) => s.exportTasksCsv(),
                      ),
                      child: const Text('Xuất CSV việc'),
                    ),
                    StampButton(
                      backgroundColor: p.pastelSky,
                      foregroundColor: p.ink,
                      borderColor: p.border,
                      shadowColor: p.shadowHard,
                      onPressed: () => _exportAndNotify(
                        context,
                        ref,
                        label: 'time_entries',
                        extension: 'csv',
                        generator: (s) => s.exportTimeEntriesCsv(),
                      ),
                      child: const Text('Xuất CSV phiên'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: p.danger),
                    onPressed: () => _confirmClearAll(context, ref),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: const Text('Xóa toàn bộ dữ liệu'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          BentoCard(
            color: p.pastelBerry,
            child: Row(
              children: [
                const MochiMascot(size: 56, mood: MochiMood.happy),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Personal Time OS v${AppConstants.appVersion}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Đồng hành cùng bé Mochi • Lưu cục bộ bằng SQLite/Drift (UUIDv7, sao lưu v${AppConstants.backupSchemaVersion}).',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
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
    final p = context.cozy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w700, color: p.ink),
              ),
            ),
            Text(
              valueLabel,
              style: TextStyle(fontWeight: FontWeight.w900, color: p.nav),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          activeColor: p.nav,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
