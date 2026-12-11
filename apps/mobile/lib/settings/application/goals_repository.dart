import '../domain/goals.dart';

/// Where the goals live: on the device, the source of truth (BR-014). Sync carries them to the server and
/// back like every other collection (FR-013). Declared by the use cases, implemented in
/// `infrastructure` (ports and adapters). One instance serves one signed-in user.
abstract interface class GoalsRepository {
  /// The saved goals, again after every change.
  Stream<GoalsLoad> watch();

  /// Stores the goals on the device; sync sends them later.
  Future<GoalsSave> save(Goals goals);
}

/// What the device holds. Failures are values, never exceptions (CODE_QUALITY: errors).
sealed class GoalsLoad {
  const GoalsLoad();
}

final class GoalsFound extends GoalsLoad {
  const GoalsFound(this.goals);

  final Goals goals;
}

/// The user has saved no goals yet: show the goals gate (BP-006).
final class GoalsMissing extends GoalsLoad {
  const GoalsMissing();
}

/// Result of saving the goals.
sealed class GoalsSave {
  const GoalsSave();
}

final class GoalsSaved extends GoalsSave {
  const GoalsSaved(this.goals);

  final Goals goals;
}

/// The goals could not be written to the device; nothing changed.
final class GoalsNotSaved extends GoalsSave {
  const GoalsNotSaved();
}

/// A field failed validation. Only the `SaveGoals` use case returns it, before it calls the repository.
final class GoalsInvalid extends GoalsSave {
  const GoalsInvalid(this.errors);

  final Map<GoalField, GoalError> errors;
}
