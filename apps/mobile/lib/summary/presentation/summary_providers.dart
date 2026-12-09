import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kernel/clock.dart';
import '../application/week_summary.dart';
import '../domain/week_summary.dart';

/// Override points (ARCHITECTURE AD9): `app/` plugs in the real adapters, tests plug in fakes. A
/// provider that is not overridden fails loudly instead of running with a hidden default.
final weekEntriesProvider = Provider<WeekEntries>(
  (ref) => throw UnimplementedError(
    'Override weekEntriesProvider in the ProviderScope.',
  ),
);

final summaryClockProvider = Provider<Clock>(
  (ref) => throw UnimplementedError(
    'Override summaryClockProvider in the ProviderScope.',
  ),
);

/// The signed-in user's goals as the summary needs them, or null while they are not known.
final weekGoalsProvider = Provider<WeekGoals?>(
  (ref) => throw UnimplementedError(
    'Override weekGoalsProvider in the ProviderScope.',
  ),
);

final watchWeekSummaryProvider = Provider(
  (ref) => WatchWeekSummary(
    ref.watch(weekEntriesProvider),
    ref.watch(summaryClockProvider),
  ),
);

/// The last 7 days, live. Without goals there is nothing to compare with, so it stays loading; the route
/// guard keeps a user without goals out of the app anyway (BP-006).
final weekSummaryProvider = StreamProvider.autoDispose<WeekSummary>((ref) {
  final goals = ref.watch(weekGoalsProvider);
  if (goals == null) return const Stream.empty();
  return ref.watch(watchWeekSummaryProvider)(goals);
});
