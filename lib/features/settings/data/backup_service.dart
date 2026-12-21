import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';

class ImportSummary {
  const ImportSummary({
    required this.categories,
    required this.tasks,
    required this.timeEntries,
    required this.settings,
  });

  final int categories;
  final int tasks;
  final int timeEntries;
  final int settings;
}

class BackupService {
  BackupService(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  /// Exports a versioned JSON snapshot (including soft-delete tombstones).
  Future<String> exportJson() async {
    final categories = await _db.select(_db.categories).get();
    final tasks = await _db.select(_db.tasks).get();
    final entries = await _db.select(_db.timeEntries).get();
    final settings = await _db.select(_db.appSettings).get();

    final payload = {
      'schemaVersion': AppConstants.backupSchemaVersion,
      'appVersion': AppConstants.appVersion,
      'exportedAtUtc': _clock.nowUtc().toIso8601String(),
      'categories': [for (final c in categories) c.toJson()],
      'tasks': [for (final t in tasks) t.toJson()],
      'timeEntries': [for (final e in entries) e.toJson()],
      'appSettings': [for (final s in settings) s.toJson()],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates a JSON backup and replaces local user data in one transaction.
  Future<ImportSummary> importJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }
    final version = decoded['schemaVersion'];
    if (version is! num ||
        version.toInt() != AppConstants.backupSchemaVersion) {
      throw FormatException(
        'Unsupported backup schemaVersion: $version (expected ${AppConstants.backupSchemaVersion}).',
      );
    }

    final categoriesList = (decoded['categories'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final tasksList = (decoded['tasks'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final entriesList = (decoded['timeEntries'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final settingsList = (decoded['appSettings'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    await _db.transaction(() async {
      await _db.delete(_db.timeEntries).go();
      await _db.delete(_db.tasks).go();
      await _db.delete(_db.categories).go();
      await _db.delete(_db.appSettings).go();
      await _db.deleteLocalState(LocalStateKeys.activeTimerJson);

      await _db.batch((b) {
        for (final row in categoriesList) {
          b.insert(_db.categories, Category.fromJson(row));
        }
        for (final row in tasksList) {
          b.insert(_db.tasks, Task.fromJson(row));
        }
        for (final row in entriesList) {
          b.insert(_db.timeEntries, TimeEntry.fromJson(row));
        }
        for (final row in settingsList) {
          b.insert(
            _db.appSettings,
            AppSetting.fromJson(row),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });

    return ImportSummary(
      categories: categoriesList.length,
      tasks: tasksList.length,
      timeEntries: entriesList.length,
      settings: settingsList.length,
    );
  }

  Future<String> exportTasksCsv() async {
    final rows = await _db.select(_db.tasks).get();
    final buffer = StringBuffer()
      ..writeln(
        'id,title,status,priority,categoryId,estimatedSeconds,dueDateUtcMs,scheduledStartUtcMs,scheduledEndUtcMs,completedAtUtcMs,deletedAtUtcMs',
      );
    for (final t in rows) {
      buffer.writeln(
        [
          t.id,
          t.title,
          t.status,
          t.priority,
          t.categoryId ?? '',
          t.estimatedSeconds?.toString() ?? '',
          t.dueDate?.toString() ?? '',
          t.scheduledStart?.toString() ?? '',
          t.scheduledEnd?.toString() ?? '',
          t.completedAt?.toString() ?? '',
          t.deletedAt?.toString() ?? '',
        ].map(escapeCsvCell).join(','),
      );
    }
    return buffer.toString();
  }

  Future<String> exportTimeEntriesCsv() async {
    final rows = await _db.select(_db.timeEntries).get();
    final buffer = StringBuffer()
      ..writeln(
        'id,taskId,entryType,startTimeUtcMs,endTimeUtcMs,durationSeconds,isManual,notes,deletedAtUtcMs',
      );
    for (final e in rows) {
      buffer.writeln(
        [
          e.id,
          e.taskId ?? '',
          e.entryType,
          e.startTimeUtc.toString(),
          e.endTimeUtc?.toString() ?? '',
          e.durationSeconds?.toString() ?? '',
          e.isManual.toString(),
          e.notes ?? '',
          e.deletedAt?.toString() ?? '',
        ].map(escapeCsvCell).join(','),
      );
    }
    return buffer.toString();
  }

  /// Writes an export string into `<Documents>/PersonalTimeOS/exports/`.
  Future<String> saveExportFile(String fileName, String content) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(
      p.join(docsDir.path, 'PersonalTimeOS', 'exports'),
    );
    await exportDir.create(recursive: true);
    final file = File(p.join(exportDir.path, fileName));
    await file.writeAsString(content);
    return file.path;
  }

  static String escapeCsvCell(String value) {
    final needsQuoting =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuoting) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  );
});
