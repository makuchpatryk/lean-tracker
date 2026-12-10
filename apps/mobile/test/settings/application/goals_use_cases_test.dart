import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/settings/application/goals_repository.dart';
import 'package:lean_tracker/settings/application/save_goals.dart';
import 'package:lean_tracker/settings/domain/goals.dart';

import '../../support/fakes.dart';

Map<GoalField, String> raw({String kcal = '2200'}) => {
  GoalField.kcal: kcal,
  GoalField.protein: '150',
  GoalField.fat: '70',
  GoalField.carbs: '240',
};

void main() {
  test(
    'invalid goals never reach the repository (FR-002 criterion 1)',
    () async {
      final repository = FakeGoalsRepository();

      final result = await SaveGoals(repository)(raw(kcal: '499'));

      expect(result, isA<GoalsInvalid>());
      expect(
        (result as GoalsInvalid).errors[GoalField.kcal],
        GoalError.outOfRange,
      );
      expect(repository.saved, isEmpty);
    },
  );

  test('valid goals are saved and returned as stored', () async {
    final repository = FakeGoalsRepository();

    final result = await SaveGoals(repository)(raw());

    const expected = Goals(kcal: 2200, protein: 150, fat: 70, carbs: 240);
    expect(result, isA<GoalsSaved>());
    expect((result as GoalsSaved).goals, expected);
    expect(repository.saved, [expected]);
  });

  test('a device failure passes through as GoalsNotSaved', () async {
    final repository = FakeGoalsRepository()
      ..saveResult = const GoalsNotSaved();

    expect(await SaveGoals(repository)(raw()), isA<GoalsNotSaved>());
  });
}
