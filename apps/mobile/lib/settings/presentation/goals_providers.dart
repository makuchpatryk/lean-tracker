import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/goals_repository.dart';
import '../application/save_goals.dart';

/// Where the goals live. `app/` overrides this with the device repository (composition root), and tests
/// override it with a fake.
final goalsRepositoryProvider = Provider<GoalsRepository>(
  (ref) => throw UnimplementedError(
    'Override goalsRepositoryProvider in the ProviderScope.',
  ),
);

final saveGoalsProvider = Provider(
  (ref) => SaveGoals(ref.watch(goalsRepositoryProvider)),
);

/// The signed-in user's goals on this device, live. It follows [goalsRepositoryProvider], which `app/`
/// rebuilds when the user changes, so one user's goals are never shown to the next. A save changes it,
/// which lets the route guard open the Diary (BP-006).
final goalsProvider = StreamProvider<GoalsLoad>(
  (ref) => ref.watch(goalsRepositoryProvider).watch(),
);
