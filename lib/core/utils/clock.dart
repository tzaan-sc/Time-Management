import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injectable clock so timer math and date logic stay deterministic in tests.
abstract class AppClock {
  DateTime nowUtc();
  int nowEpochMs() => nowUtc().millisecondsSinceEpoch;
  DateTime nowLocal() => nowUtc().toLocal();
}

class SystemClock extends AppClock {
  @override
  DateTime nowUtc() => DateTime.now().toUtc();
}

final clockProvider = Provider<AppClock>((ref) => SystemClock());
