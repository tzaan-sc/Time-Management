import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/cozy_palette.dart';

class AppPreferences {
  const AppPreferences({
    this.themeMode = ThemeMode.system,
    this.paletteId = CozyPaletteId.matcha,
    this.pomodoroFocusSec = AppConstants.defaultPomodoroFocusSec,
    this.shortBreakSec = AppConstants.defaultShortBreakSec,
    this.longBreakSec = AppConstants.defaultLongBreakSec,
    this.dailyBudgetSec = AppConstants.defaultDailyBudgetSec,
    this.workdayStartHour = AppConstants.defaultWorkdayStartHour,
    this.workdayEndHour = AppConstants.defaultWorkdayEndHour,
  });

  final ThemeMode themeMode;
  final CozyPaletteId paletteId;
  final int pomodoroFocusSec;
  final int shortBreakSec;
  final int longBreakSec;
  final int dailyBudgetSec;
  final int workdayStartHour;
  final int workdayEndHour;
}

class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<AppPreferences> loadPreferences() async {
    final rows = await _db.select(_db.appSettings).get();
    return _decodeRows(rows);
  }

  Stream<AppPreferences> watchPreferences() {
    return _db.select(_db.appSettings).watch().map(_decodeRows);
  }

  AppPreferences _decodeRows(List<AppSetting> rows) {
    final map = {for (final row in rows) row.key: row.valueJson};
    return AppPreferences(
      themeMode: _parseThemeMode(map[SettingKeys.themeMode]),
      paletteId: _parsePalette(map[SettingKeys.paletteId]),
      pomodoroFocusSec: _parseInt(
        map[SettingKeys.pomodoroFocusSec],
        AppConstants.defaultPomodoroFocusSec,
      ),
      shortBreakSec: _parseInt(
        map[SettingKeys.shortBreakSec],
        AppConstants.defaultShortBreakSec,
      ),
      longBreakSec: _parseInt(
        map[SettingKeys.longBreakSec],
        AppConstants.defaultLongBreakSec,
      ),
      dailyBudgetSec: _parseInt(
        map[SettingKeys.dailyBudgetSec],
        AppConstants.defaultDailyBudgetSec,
      ),
      workdayStartHour: _parseInt(
        map[SettingKeys.workdayStartHour],
        AppConstants.defaultWorkdayStartHour,
      ),
      workdayEndHour: _parseInt(
        map[SettingKeys.workdayEndHour],
        AppConstants.defaultWorkdayEndHour,
      ),
    );
  }

  Future<void> setThemeMode(ThemeMode mode) => _db.putSettingJson(
    SettingKeys.themeMode,
    jsonEncode(mode.name),
    scope: SettingScopes.device,
  );

  Future<void> setPalette(CozyPaletteId palette) => _db.putSettingJson(
    SettingKeys.paletteId,
    jsonEncode(palette.id),
    scope: SettingScopes.device,
  );

  Future<void> setIntSetting(
    String key,
    int value, {
    String scope = SettingScopes.user,
  }) => _db.putSettingJson(key, jsonEncode(value), scope: scope);

  static ThemeMode _parseThemeMode(String? raw) {
    if (raw == null) return ThemeMode.system;
    try {
      final decoded = jsonDecode(raw);
      return ThemeMode.values.firstWhere(
        (m) => m.name == decoded,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      return ThemeMode.system;
    }
  }

  static CozyPaletteId _parsePalette(String? raw) {
    if (raw == null) return CozyPaletteId.matcha;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is String) return CozyPaletteId.fromId(decoded);
    } catch (_) {}
    return CozyPaletteId.matcha;
  }

  static int _parseInt(String? raw, int fallback) {
    if (raw == null) return fallback;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is num) return decoded.toInt();
    } catch (_) {}
    return fallback;
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(appDatabaseProvider));
});

final appPreferencesProvider = StreamProvider<AppPreferences>((ref) {
  return ref.watch(settingsRepositoryProvider).watchPreferences();
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  return ref.watch(appPreferencesProvider).value?.themeMode ?? ThemeMode.system;
});

final paletteIdProvider = Provider<CozyPaletteId>((ref) {
  return ref.watch(appPreferencesProvider).value?.paletteId ??
      CozyPaletteId.matcha;
});
