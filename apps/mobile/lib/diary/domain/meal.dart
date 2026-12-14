import '../../kernel/limits/limits.dart';

/// The id of a meal in the user's list (BR-005). A default meal has a fixed id, a custom one a uuid. An
/// entry holds the id of its meal; the name and the order come from the list ([UserMeal]).
extension type const Meal(String id) {
  /// The meal with this id, or null when the id is not 1 to 64 characters. The list of meals does not
  /// have to contain it (BR-005). Ids from outside (the database, the server, a link) go through here.
  static Meal? tryParse(String id) =>
      id.runes.length >= Limits.mealIdMin && id.runes.length <= Limits.mealIdMax
      ? Meal(id)
      : null;

  /// The five meals every user starts with, in the order the Diary shows them. The ids of the first
  /// four are the ones entries have always used, so older entries keep their meal.
  static const breakfast = Meal('breakfast');
  static const secondBreakfast = Meal('second_breakfast');
  static const lunch = Meal('lunch');
  static const snack = Meal('snack');
  static const dinner = Meal('dinner');

  static const defaults = [breakfast, secondBreakfast, lunch, snack, dinner];
}

/// One meal of the user's list: its id, an optional name and its place in the Diary. A default meal
/// without a [name] is shown with its translated name; once the user renames it, [name] wins.
final class UserMeal {
  const UserMeal({required this.meal, required this.position, this.name});

  final Meal meal;
  final int position;
  final String? name;

  UserMeal copyWith({int? position, String? name}) => UserMeal(
    meal: meal,
    position: position ?? this.position,
    name: name ?? this.name,
  );

  @override
  bool operator ==(Object other) =>
      other is UserMeal &&
      other.meal == meal &&
      other.position == position &&
      other.name == name;

  @override
  int get hashCode => Object.hash(meal, position, name);

  @override
  String toString() => 'UserMeal(${meal.id}, position: $position, name: $name)';
}

/// The five default meals as a list, in order, with no custom names.
const defaultUserMeals = [
  UserMeal(meal: Meal.breakfast, position: 0),
  UserMeal(meal: Meal.secondBreakfast, position: 1),
  UserMeal(meal: Meal.lunch, position: 2),
  UserMeal(meal: Meal.snack, position: 3),
  UserMeal(meal: Meal.dinner, position: 4),
];
