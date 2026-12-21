import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:personal_time_os/core/constants/app_constants.dart';
import 'package:personal_time_os/core/database/app_database.dart';
import 'package:personal_time_os/core/utils/id_generator.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'seeds 4 default categories with stable seedKeys and deviceId',
    () async {
      final cats = await db.select(db.categories).get();
      expect(cats.length, 4);
      expect(
        cats.map((c) => c.seedKey).toSet(),
        equals({'study', 'work', 'personal', 'entertainment'}),
      );
      // Calling seedDefaults again must be idempotent.
      await db.seedDefaults();
      expect((await db.select(db.categories).get()).length, 4);

      final deviceId = await db.getLocalState(LocalStateKeys.deviceId);
      expect(deviceId, isNotNull);
      expect(deviceId!.length, 36);
    },
  );

  test('generateId produces RFC 9562 UUIDv7 strings', () {
    final id1 = generateId();
    final id2 = generateId();
    expect(id1.length, 36);
    expect(id1[14], '7'); // version nibble
    expect(id1, isNot(equals(id2)));
  });

  test('enforces scheduled_end > scheduled_start constraint', () async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    expect(
      () => db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              id: generateId(),
              title: 'Invalid block',
              scheduledStart: Value(now + 3600000),
              scheduledEnd: Value(now),
              createdAt: now,
              updatedAt: now,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('enforces foreign keys with ON DELETE SET NULL', () async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final cat = (await db.select(db.categories).get()).first;
    final taskId = generateId();
    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            id: taskId,
            categoryId: Value(cat.id),
            title: 'Read chapter 1',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await (db.delete(db.categories)..where((c) => c.id.equals(cat.id))).go();
    final reloaded = await (db.select(
      db.tasks,
    )..where((t) => t.id.equals(taskId))).getSingle();
    expect(reloaded.categoryId, isNull);
  });

  test('upserts app_settings and local_state cleanly', () async {
    await db.putSettingJson(SettingKeys.themeMode, '"dark"');
    await db.putSettingJson(SettingKeys.themeMode, '"light"');
    expect(await db.getSettingJson(SettingKeys.themeMode), '"light"');

    await db.putLocalState(LocalStateKeys.lastSyncCursor, '42');
    expect(await db.getLocalState(LocalStateKeys.lastSyncCursor), '42');
    await db.deleteLocalState(LocalStateKeys.lastSyncCursor);
    expect(await db.getLocalState(LocalStateKeys.lastSyncCursor), isNull);
  });
}
