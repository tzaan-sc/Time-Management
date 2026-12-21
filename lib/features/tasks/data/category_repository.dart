import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/id_generator.dart';

class CategoryRepository {
  CategoryRepository(this._db, this._clock);

  final AppDatabase _db;
  final AppClock _clock;

  Stream<List<Category>> watchCategories() {
    return (_db.select(_db.categories)
          ..where((c) => c.deletedAt.isNull())
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .watch();
  }

  Future<List<Category>> getCategories() {
    return (_db.select(_db.categories)
          ..where((c) => c.deletedAt.isNull())
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .get();
  }

  Future<Category> createCategory({
    required String name,
    required String colorHex,
    required String iconName,
  }) async {
    final now = _clock.nowEpochMs();
    final existing = await getCategories();
    final id = generateId();
    final companion = CategoriesCompanion.insert(
      id: id,
      name: name.trim(),
      colorHex: colorHex,
      iconName: iconName,
      sortOrder: Value(existing.length),
      createdAt: now,
      updatedAt: now,
      syncStatus: const Value(SyncStatusValues.pending),
    );
    await _db.into(_db.categories).insert(companion);
    return (_db.select(
      _db.categories,
    )..where((c) => c.id.equals(id))).getSingle();
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    required String colorHex,
    required String iconName,
  }) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name.trim()),
        colorHex: Value(colorHex),
        iconName: Value(iconName),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }

  Future<void> softDeleteCategory(String id) async {
    final now = _clock.nowEpochMs();
    await _db.transaction(() async {
      await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          syncStatus: const Value(SyncStatusValues.pending),
        ),
      );
      await (_db.update(
        _db.tasks,
      )..where((t) => t.categoryId.equals(id) & t.deletedAt.isNull())).write(
        TasksCompanion(
          categoryId: const Value(null),
          updatedAt: Value(now),
          syncStatus: const Value(SyncStatusValues.pending),
        ),
      );
    });
  }

  Future<void> restoreCategory(String id) async {
    final now = _clock.nowEpochMs();
    await (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(now),
        syncStatus: const Value(SyncStatusValues.pending),
      ),
    );
  }
}

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(clockProvider),
  );
});
