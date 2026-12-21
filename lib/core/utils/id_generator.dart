import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// Generates a time-sortable UUIDv7 string matching our sync-ready contract.
String generateId() => _uuid.v7();
