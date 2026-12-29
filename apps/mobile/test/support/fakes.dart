import 'dart:async';

import 'package:lean_tracker/auth/auth.dart';
import 'package:lean_tracker/diary/application/day_history.dart';
import 'package:lean_tracker/diary/application/entry_repository.dart';
import 'package:lean_tracker/diary/application/meal_history.dart';
import 'package:lean_tracker/diary/application/meal_repository.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/application/entry_usage_recorder.dart';
import 'package:lean_tracker/diary/domain/diary_entry.dart';
import 'package:lean_tracker/diary/domain/product_snapshot.dart';
import 'package:lean_tracker/diary/domain/units.dart';
import 'package:lean_tracker/kernel/clock.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/kernel/uuid.dart';
import 'package:lean_tracker/settings/settings.dart';
import 'package:lean_tracker/summary/application/week_summary.dart';

/// Records calls and answers with [result]. [emit] plays a change of the status.
class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({
    AuthStatus initial = AuthStatus.signedOut,
    this.result = const AuthOk(),
    this.currentUserId = 'user-1',
  }) : _current = initial;

  AuthResult result;

  /// Set it to play the signed-in user's id.
  @override
  String? currentUserId;
  final calls = <String>[];
  final _controller = StreamController<AuthStatus>.broadcast();
  AuthStatus _current;

  void emit(AuthStatus status) {
    _current = status;
    _controller.add(status);
  }

  @override
  Stream<AuthStatus> get status => _controller.stream;

  @override
  AuthStatus get current => _current;

  /// The access token of the session, or null when there is none.
  String? token;

  @override
  Future<String?> accessToken() async => token;

  @override
  ReauthMethod? reauthMethod = ReauthMethod.password;

  final _accountGone = StreamController<void>.broadcast();

  /// Plays the moment the stored session is found deleted.
  void emitAccountGone() => _accountGone.add(null);

  @override
  Stream<void> get accountGone => _accountGone.stream;

  final _linkFailures = StreamController<AuthFailure>.broadcast();

  /// Plays a sign-in link that did not work.
  void emitLinkFailure(AuthFailure failure) => _linkFailures.add(failure);

  @override
  Stream<AuthFailure> get linkFailures => _linkFailures.stream;

  /// What re-authentication answers.
  AuthResult reauthResult = const AuthOk();

  @override
  Future<AuthResult> reauthenticate(Password password) async {
    calls.add('reauthenticate');
    return reauthResult;
  }

  @override
  Future<AuthResult> reauthenticateWithProvider(SocialProvider provider) async {
    calls.add('reauthenticateWithProvider:${provider.name}');
    return reauthResult;
  }

  @override
  Future<AuthResult> signUp(Email email, Password password) async {
    calls.add('signUp');
    return result;
  }

  /// When set, [signIn] waits for it: lets a test look at the screen while sign-in is running.
  Completer<void>? signInGate;

  @override
  Future<AuthResult> signIn(Email email, Password password) async {
    calls.add('signIn');
    await signInGate?.future;
    return result;
  }

  @override
  Future<AuthResult> signInWithProvider(SocialProvider provider) async {
    calls.add('signInWithProvider:${provider.name}');
    return result;
  }

  @override
  Future<AuthResult> requestPasswordReset(Email email) async {
    calls.add('requestPasswordReset');
    return result;
  }

  @override
  Future<AuthResult> setNewPassword(Password password) async {
    calls.add('setNewPassword');
    return result;
  }

  @override
  Future<AuthResult> signOut() async {
    calls.add('signOut');
    return result;
  }
}

class FakeGoalsRepository implements GoalsRepository {
  FakeGoalsRepository({GoalsLoad initial = const GoalsMissing()})
    : _current = initial;

  GoalsLoad _current;
  final _changes = StreamController<GoalsLoad>.broadcast();

  /// The answer of [save]; null saves, stores and echoes the goals.
  GoalsSave? saveResult;
  final saved = <Goals>[];

  /// Plays a change of the stored goals, like a pull from the server.
  void emit(GoalsLoad value) {
    _current = value;
    _changes.add(value);
  }

  @override
  Stream<GoalsLoad> watch() async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  Future<GoalsSave> save(Goals goals) async {
    saved.add(goals);
    final result = saveResult ?? GoalsSaved(goals);
    if (result is GoalsSaved) emit(GoalsFound(result.goals));
    return result;
  }
}

/// In-memory [EntryRepository]. Like the real one it hides soft-deleted entries and orders a day by
/// `updatedAt`, then `id`. Set [failSaves] to make every save fail.
/// In-memory [MealRepository]: starts with the five default meals; a deletion is recorded in [deleted]
/// with the meal that took the entries (the entries themselves live in another fake).
/// A [MealHistory] that answers [complete] and counts its calls.
class FakeMealHistory implements MealHistory {
  FakeMealHistory({this.complete = true});

  bool complete;
  var calls = 0;

  @override
  Future<bool> ensureComplete() async {
    calls++;
    return complete;
  }
}

class FakeMealRepository implements MealRepository {
  FakeMealRepository({List<UserMeal>? meals})
    : _meals = [...(meals ?? defaultUserMeals)];

  List<UserMeal> _meals;
  final _changes = StreamController<void>.broadcast();
  bool failSaves = false;

  /// Every call of [save], with the time it was stamped with.
  final saves = <(List<UserMeal>, DateTime)>[];

  /// Every call of [delete]: the meal that went and the meal that took its entries.
  final deleted = <(Meal, Meal)>[];

  List<UserMeal> _sorted() {
    final list = [..._meals];
    list.sort((a, b) {
      final byPosition = a.position.compareTo(b.position);
      return byPosition != 0 ? byPosition : a.meal.id.compareTo(b.meal.id);
    });
    return list;
  }

  @override
  Stream<List<UserMeal>> watchMeals() async* {
    yield _sorted();
    await for (final _ in _changes.stream) {
      yield _sorted();
    }
  }

  @override
  Future<List<UserMeal>> meals() async => _sorted();

  @override
  Future<SaveResult> save(List<UserMeal> meals, DateTime now) async {
    if (failSaves) return const SaveFailed();
    saves.add((meals, now));
    for (final m in meals) {
      _meals = [
        for (final old in _meals)
          if (old.meal != m.meal) old,
        m,
      ];
    }
    _changes.add(null);
    return const Saved();
  }

  @override
  Future<SaveResult> delete({
    required Meal meal,
    required Meal moveTo,
    required DateTime now,
  }) async {
    if (failSaves) return const SaveFailed();
    deleted.add((meal, moveTo));
    _meals = [
      for (final m in _meals)
        if (m.meal != meal) m,
    ];
    _changes.add(null);
    return const Saved();
  }
}

class FakeEntryRepository implements EntryRepository {
  final _rows = <String, DiaryEntry>{};
  final _changes = StreamController<void>.broadcast();
  bool failSaves = false;
  final saves = <DiaryEntry>[];

  /// Every stored entry, soft-deleted ones included.
  List<DiaryEntry> get stored => _rows.values.toList();

  List<DiaryEntry> _day(LocalDate date) {
    final live = _rows.values
        .where((e) => e.entryDate == date && e.deletedAt == null)
        .toList();
    live.sort((a, b) {
      final byTime = a.updatedAt.compareTo(b.updatedAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return live;
  }

  @override
  Stream<List<DiaryEntry>> watchDay(LocalDate date) async* {
    yield _day(date);
    await for (final _ in _changes.stream) {
      yield _day(date);
    }
  }

  List<DiaryEntry> _range(LocalDate from, LocalDate to) {
    final live = _rows.values
        .where(
          (e) =>
              e.deletedAt == null &&
              e.entryDate.compareTo(from) >= 0 &&
              e.entryDate.compareTo(to) <= 0,
        )
        .toList();
    live.sort((a, b) {
      final byDate = a.entryDate.compareTo(b.entryDate);
      if (byDate != 0) return byDate;
      final byTime = a.updatedAt.compareTo(b.updatedAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return live;
  }

  @override
  Stream<List<DiaryEntry>> watchRange(LocalDate from, LocalDate to) async* {
    yield _range(from, to);
    await for (final _ in _changes.stream) {
      yield _range(from, to);
    }
  }

  @override
  Future<DiaryEntry?> findById(String id) async {
    final row = _rows[id];
    return row == null || row.deletedAt != null ? null : row;
  }

  @override
  Future<SaveResult> save(DiaryEntry entry) async {
    if (failSaves) return const SaveFailed();
    saves.add(entry);
    _rows[entry.id] = entry;
    _changes.add(null);
    return const Saved();
  }

  /// Every call of [detachProduct]: the product id.
  final detached = <String>[];

  @override
  Future<SaveResult> detachProduct(String productId, DateTime now) async {
    detached.add(productId);
    return const Saved();
  }

  @override
  Future<SaveResult> saveAll(List<DiaryEntry> entries) async {
    if (failSaves) return const SaveFailed();
    saves.addAll(entries);
    for (final entry in entries) {
      _rows[entry.id] = entry;
    }
    _changes.add(null);
    return const Saved();
  }
}

/// A clock that stands still until a test moves it.
class FakeClock implements Clock {
  FakeClock([DateTime? start])
    : current = start ?? DateTime.utc(2026, 11, 25, 8);

  DateTime current;

  @override
  DateTime now() => current;
}

/// Hands out `id-1`, `id-2`, ...
class FakeUuid implements Uuid {
  var _n = 0;

  @override
  String v4() => 'id-${++_n}';
}

/// Records the snapshots it was asked to turn into products and answers with [saved].

/// Records the usages it was told about. [fail] makes it throw, to prove a recorder error is swallowed.
class FakeEntryUsageRecorder implements EntryUsageRecorder {
  FakeEntryUsageRecorder({this.fail = false});

  bool fail;
  final recorded =
      <({ProductSnapshot snapshot, double quantity, EntryUnit unit})>[];

  @override
  Future<void> record(
    ProductSnapshot snapshot,
    double quantity,
    EntryUnit unit,
  ) async {
    if (fail) throw Exception('recorder failed');
    recorded.add((snapshot: snapshot, quantity: quantity, unit: unit));
  }
}

/// Answers [status] for every day, and records which days were asked for.
class FakeDayHistory implements DayHistory {
  FakeDayHistory([this.status = DayHistoryStatus.available]);

  DayHistoryStatus status;
  final asked = <LocalDate>[];

  @override
  Future<DayHistoryStatus> ensureDay(LocalDate date) async {
    asked.add(date);
    return status;
  }
}

/// Answers [status] for every range, and records which ranges were asked for.
class FakeWeekHistory implements WeekHistory {
  FakeWeekHistory([this.status = WeekHistoryStatus.available]);

  WeekHistoryStatus status;
  final asked = <({LocalDate from, LocalDate to})>[];

  @override
  Future<WeekHistoryStatus> ensureRange(LocalDate from, LocalDate to) async {
    asked.add((from: from, to: to));
    return status;
  }
}
