import 'package:material_ui/material_ui.dart';

abstract final class AppConstants {
  static const String appName = 'Personal Time OS';
  static const String appVersion = '0.1.0';
  static const int backupSchemaVersion = 1;

  static const int defaultPomodoroFocusSec = 25 * 60;
  static const int defaultShortBreakSec = 5 * 60;
  static const int defaultLongBreakSec = 15 * 60;
  static const int defaultPomodoroRoundsBeforeLongBreak = 4;
  static const int defaultDailyBudgetSec = 8 * 3600;
  static const int defaultWorkdayStartHour = 8;
  static const int defaultWorkdayEndHour = 22;
  static const int forgottenTimerThresholdSec = 3 * 3600;
}

abstract final class SettingKeys {
  static const String themeMode = 'theme_mode';
  static const String paletteId = 'palette_id';
  static const String pomodoroFocusSec = 'pomodoro_focus_sec';
  static const String shortBreakSec = 'short_break_sec';
  static const String longBreakSec = 'long_break_sec';
  static const String dailyBudgetSec = 'daily_budget_sec';
  static const String workdayStartHour = 'workday_start_hour';
  static const String workdayEndHour = 'workday_end_hour';
}

abstract final class LocalStateKeys {
  static const String deviceId = 'device_id';
  static const String activeTimerJson = 'active_timer_json';
  static const String lastSyncCursor = 'last_sync_cursor';
  static const String lastSyncAt = 'last_sync_at';
}

enum TaskPriority {
  none('none', 'Bình thường', 0),
  low('low', 'Thấp', 1),
  medium('medium', 'Vừa', 2),
  high('high', 'Cao', 3);

  const TaskPriority(this.value, this.label, this.rank);
  final String value;
  final String label;
  final int rank;

  static TaskPriority fromValue(String raw) {
    return TaskPriority.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => TaskPriority.none,
    );
  }

  Color color(ColorScheme scheme) => switch (this) {
    TaskPriority.none => scheme.outline,
    TaskPriority.low => const Color(0xFF5A96C8),
    TaskPriority.medium => const Color(0xFFEFA53A),
    TaskPriority.high => const Color(0xFFD9534F),
  };
}

enum TaskStatus {
  inbox('inbox', 'Hộp đến'),
  todo('todo', 'Cần làm'),
  inProgress('in_progress', 'Đang làm'),
  completed('completed', 'Đã xong'),
  cancelled('cancelled', 'Đã hủy');

  const TaskStatus(this.value, this.label);
  final String value;
  final String label;

  bool get isClosed =>
      this == TaskStatus.completed || this == TaskStatus.cancelled;

  static TaskStatus fromValue(String raw) {
    return TaskStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => TaskStatus.inbox,
    );
  }
}

enum TimeEntryType {
  stopwatch('stopwatch', 'Tự do'),
  pomodoro('pomodoro', 'Pomodoro'),
  shortBreak('short_break', 'Nghỉ ngắn'),
  longBreak('long_break', 'Nghỉ dài');

  const TimeEntryType(this.value, this.label);
  final String value;
  final String label;

  bool get isBreak =>
      this == TimeEntryType.shortBreak || this == TimeEntryType.longBreak;

  static TimeEntryType fromValue(String raw) {
    return TimeEntryType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => TimeEntryType.stopwatch,
    );
  }
}

abstract final class SyncStatusValues {
  static const String pending = 'pending';
  static const String synced = 'synced';
  static const String conflict = 'conflict';
}

abstract final class SettingScopes {
  static const String device = 'device';
  static const String user = 'user';
}
