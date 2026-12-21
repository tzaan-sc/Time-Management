import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../utils/id_generator.dart';
import 'seed_data.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Categories, Tasks, TimeEntries, AppSettings, LocalState],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : _isInMemory = executor != null,
      super(executor ?? _openConnection());

  factory AppDatabase.forTesting(QueryExecutor executor) =>
      AppDatabase(executor);

  final bool _isInMemory;

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'personal_time_os',
      native: const DriftNativeOptions(shareAcrossIsolates: false),
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await seedDefaults();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (!_isInMemory) {
        await customStatement('PRAGMA journal_mode = WAL');
      }
      await _ensureLocalDeviceId();
    },
  );

  /// Idempotently seeds default categories using stable `seedKey` markers.
  Future<void> seedDefaults() async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await (select(
      categories,
    )..where((c) => c.seedKey.isNotNull())).get();
    final existingKeys = existing.map((c) => c.seedKey).toSet();

    await batch((b) {
      for (final seed in defaultSeedCategories) {
        if (existingKeys.contains(seed.seedKey)) continue;
        b.insert(
          categories,
          CategoriesCompanion.insert(
            id: generateId(),
            seedKey: Value(seed.seedKey),
            name: seed.name,
            colorHex: seed.colorHex,
            iconName: seed.iconName,
            sortOrder: Value(seed.sortOrder),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
      }
    });
  }

  Future<void> _ensureLocalDeviceId() async {
    final existing = await (select(
      localState,
    )..where((s) => s.key.equals(LocalStateKeys.deviceId))).getSingleOrNull();
    if (existing != null) return;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(localState).insert(
      LocalStateCompanion.insert(
        key: LocalStateKeys.deviceId,
        valueText: generateId(),
        updatedAt: nowMs,
      ),
    );
  }

  Future<String?> getSettingJson(String key) async {
    final row = await (select(
      appSettings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.valueJson;
  }

  Stream<String?> watchSettingJson(String key) {
    return (select(appSettings)..where((s) => s.key.equals(key)))
        .watchSingleOrNull()
        .map((r) => r?.valueJson);
  }

  Future<void> putSettingJson(
    String key,
    String valueJson, {
    String scope = SettingScopes.device,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(
        key: key,
        valueJson: valueJson,
        scope: Value(scope),
        updatedAt: nowMs,
      ),
    );
  }

  Future<String?> getLocalState(String key) async {
    final row = await (select(
      localState,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.valueText;
  }

  Future<void> putLocalState(String key, String valueText) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(localState).insertOnConflictUpdate(
      LocalStateCompanion.insert(
        key: key,
        valueText: valueText,
        updatedAt: nowMs,
      ),
    );
  }

  Future<void> deleteLocalState(String key) async {
    await (delete(localState)..where((s) => s.key.equals(key))).go();
  }

  /// Clears user data rows safely (keeps `local_state.device_id`).
  Future<void> clearAllUserData() async {
    await transaction(() async {
      await delete(timeEntries).go();
      await delete(tasks).go();
      await delete(categories).go();
      await delete(appSettings).go();
      await deleteLocalState(LocalStateKeys.activeTimerJson);
      await seedDefaults();
    });
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
