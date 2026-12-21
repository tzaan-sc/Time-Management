import 'package:material_ui/material_ui.dart';

class SeedCategory {
  const SeedCategory({
    required this.seedKey,
    required this.name,
    required this.colorHex,
    required this.iconName,
    required this.sortOrder,
  });

  final String seedKey;
  final String name;
  final String colorHex;
  final String iconName;
  final int sortOrder;
}

const List<SeedCategory> defaultSeedCategories = [
  SeedCategory(
    seedKey: 'study',
    name: 'Study',
    colorHex: '#3B82F6',
    iconName: 'book',
    sortOrder: 0,
  ),
  SeedCategory(
    seedKey: 'work',
    name: 'Work',
    colorHex: '#6366F1',
    iconName: 'briefcase',
    sortOrder: 1,
  ),
  SeedCategory(
    seedKey: 'personal',
    name: 'Personal',
    colorHex: '#10B981',
    iconName: 'user',
    sortOrder: 2,
  ),
  SeedCategory(
    seedKey: 'entertainment',
    name: 'Entertainment',
    colorHex: '#F59E0B',
    iconName: 'gamepad',
    sortOrder: 3,
  ),
];

const Map<String, IconData> categoryIcons = {
  'book': Icons.menu_book_rounded,
  'briefcase': Icons.work_rounded,
  'user': Icons.person_rounded,
  'gamepad': Icons.sports_esports_rounded,
  'fitness': Icons.fitness_center_rounded,
  'code': Icons.code_rounded,
  'palette': Icons.palette_rounded,
  'home': Icons.home_rounded,
  'heart': Icons.favorite_rounded,
  'label': Icons.label_rounded,
};

const List<String> categoryColorPalette = [
  '#3B82F6',
  '#6366F1',
  '#10B981',
  '#F59E0B',
  '#EF4444',
  '#EC4899',
  '#06B6D4',
  '#8B5CF6',
  '#64748B',
];

IconData resolveCategoryIcon(String iconName) {
  return categoryIcons[iconName] ?? Icons.label_rounded;
}

Color parseHexColor(String hex, {Color fallback = const Color(0xFF6366F1)}) {
  final cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length == 6) {
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed != null) return Color(parsed);
  }
  if (cleaned.length == 8) {
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return fallback;
}
