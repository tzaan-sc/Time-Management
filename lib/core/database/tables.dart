import 'package:drift/drift.dart';

import '../constants/app_constants.dart';

/// Shared sync metadata columns matching `docs/DATABASE_SCHEMA.md`.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant(SyncStatusValues.pending))();
  IntColumn get serverSyncSeq => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(name: 'idx_categories_user_seed', columns: {#userId, #seedKey})
@TableIndex(name: 'idx_categories_updated', columns: {#updatedAt})
class Categories extends Table with SyncColumns {
  TextColumn get seedKey => text().nullable()();
  TextColumn get name => text()();
  TextColumn get colorHex => text()();
  TextColumn get iconName => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@TableIndex(name: 'idx_tasks_status_due', columns: {#status, #dueDate})
@TableIndex(name: 'idx_tasks_scheduled_start', columns: {#scheduledStart})
@TableIndex(name: 'idx_tasks_category', columns: {#categoryId})
@TableIndex(name: 'idx_tasks_updated', columns: {#updatedAt})
class Tasks extends Table with SyncColumns {
  TextColumn get categoryId => text().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get priority => text().withDefault(const Constant('none'))();
  TextColumn get status => text().withDefault(const Constant('inbox'))();
  IntColumn get estimatedSeconds => integer().nullable()();
  IntColumn get dueDate => integer().nullable()();
  IntColumn get scheduledStart => integer().nullable()();
  IntColumn get scheduledEnd => integer().nullable()();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();
  IntColumn get completedAt => integer().nullable()();

  @override
  List<String> get customConstraints => const [
    'CHECK (scheduled_end IS NULL OR scheduled_start IS NULL OR scheduled_end > scheduled_start)',
  ];
}

@TableIndex(
  name: 'idx_time_entries_task_start',
  columns: {#taskId, #startTimeUtc},
)
@TableIndex(name: 'idx_time_entries_start', columns: {#startTimeUtc})
@TableIndex(name: 'idx_time_entries_updated', columns: {#updatedAt})
class TimeEntries extends Table with SyncColumns {
  TextColumn get taskId =>
      text().nullable().references(Tasks, #id, onDelete: KeyAction.setNull)();
  TextColumn get entryType => text()();
  IntColumn get startTimeUtc => integer()();
  IntColumn get endTimeUtc => integer().nullable()();
  IntColumn get plannedDurationSeconds => integer().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  BoolColumn get isManual => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();
  TextColumn get scope =>
      text().withDefault(const Constant(SettingScopes.device))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class LocalState extends Table {
  TextColumn get key => text()();
  TextColumn get valueText => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
