import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../account/account.dart';
import '../auth/auth.dart';
import '../diary/diary.dart';
import '../gen/rest_client.dart';
import '../kernel/clock.dart';
import '../kernel/local_date.dart';
import '../kernel/uuid.dart';
import '../products/products.dart';
import '../reminders/reminders.dart';
import '../settings/settings.dart';
import '../summary/summary.dart';
import '../sync/sync.dart';
import 'account_adapters.dart';
import 'account_gone.dart';
import 'config.dart';
import 'database.dart';
import 'http_client.dart';
import 'local_user_data.dart';
import 'product_adapters.dart';
import 'reminder_adapters.dart';
import 'route_guard.dart';
import 'summary_adapters.dart';
import 'sync_adapters.dart';

/// Riverpod providers of the composition root (ARCHITECTURE AD9). The modules declare the providers
/// their screens need; this file plugs in the real adapters and derives what the router watches.

/// The real adapters, for the root `ProviderScope`. Tests build their own list with fakes.
List<Override> appOverrides() => [
  authGatewayProvider.overrideWith((ref) {
    final gateway = ApiAuthGateway(
      dio: createAuthDio(baseUrl: AppConfig.apiBaseUrl),
      store: const AuthSessionStore(),
      openPage: openAuthPage,
      callbackUrl: AppConfig.authCallbackUrl,
      links: authLinks(),
    );
    ref.onDispose(gateway.dispose);
    return gateway;
  }),
  // The goals live on the device and sync carries them (BR-014, FR-013). Rebuilt when the user changes.
  goalsRepositoryProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutGoals();
    return DriftGoalsRepository(
      ref.watch(appDatabaseProvider),
      userId,
      const SystemClock(),
    );
  }),
  // Rebuilt when the user changes, so a new user never reads the previous user's scope (BR-001).
  entryRepositoryProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutEntries();
    return DriftEntryRepository(ref.watch(appDatabaseProvider), userId);
  }),
  // The meals of the signed-in user (BR-005); rebuilt when the user changes.
  mealRepositoryProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutMeals();
    return DriftMealRepository(ref.watch(appDatabaseProvider), userId);
  }),
  // The device products of the signed-in user: own, favorites, recents (BR-001).
  localProductsProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutProducts();
    return DriftLocalProducts(ref.watch(appDatabaseProvider), userId);
  }),
  favoritesStoreProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutFavorites();
    return DriftFavorites(ref.watch(appDatabaseProvider), userId);
  }),
  recentsStoreProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutRecents();
    return DriftRecents(ref.watch(appDatabaseProvider), userId);
  }),
  // The cache of Open Food Facts products of the signed-in user (BR-001, AD13).
  offProductCacheProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutOffCache();
    return DriftOffProductCache(ref.watch(appDatabaseProvider), userId);
  }),
  productsApiProvider.overrideWith(
    (ref) => ApiProducts(ref.watch(restClientProvider).products),
  ),
  productsClockProvider.overrideWithValue(const SystemClock()),
  productsUuidProvider.overrideWithValue(RandomUuid()),
  scannerViewBuilderProvider.overrideWithValue(cameraScannerView),
  openSystemSettingsProvider.overrideWithValue(openAppSettings),
  ownProductListenerProvider.overrideWith(
    (ref) => DetachingProductListener(ref.watch(detachProductProvider)),
  ),
  entryUsageRecorderProvider.overrideWith(
    (ref) => ProductsUsageRecorder(ref.watch(recordRecentProvider)),
  ),
  dailyGoalsProvider.overrideWith((ref) {
    final load = ref.watch(goalsProvider).value;
    return switch (load) {
      GoalsFound(:final goals) => DailyGoals(
        kcal: goals.kcal,
        protein: goals.protein,
        fat: goals.fat,
        carbs: goals.carbs,
      ),
      GoalsMissing() || null => null,
    };
  }),
  // Reminders (FR-012): the times live on this phone per user; the notifications are the system's.
  reminderStoreProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutReminders();
    return DriftReminderStore(ref.watch(appDatabaseProvider), userId);
  }),
  reminderSchedulerProvider.overrideWithValue(LocalNotificationsScheduler()),
  reminderTextsProvider.overrideWithValue(const DeviceReminderTexts()),
  openNotificationSettingsProvider.overrideWithValue(openNotificationSettings),
  // Account deletion (FR-016): the server, the identity service and the local wipe, plugged in here.
  deleteAccountProvider.overrideWith(
    (ref) => DeleteAccount(
      reauth: AuthReauthenticator(ref.watch(authGatewayProvider)),
      api: ApiAccount(ref.watch(restClientProvider).account),
      cleaner: LocalUserWipe(ref.watch(clearLocalUserDataProvider)),
      session: GatewaySession(ref.watch(authGatewayProvider)),
    ),
  ),
  // A deletion that stopped half way is finished when the API answers ACCOUNT_DELETED (FR-016).
  finishAccountDeletionProvider.overrideWith(
    (ref) => FinishAccountDeletion(
      ApiAccount(ref.watch(restClientProvider).account),
    ),
  ),
  clockProvider.overrideWithValue(const SystemClock()),
  uuidProvider.overrideWithValue(RandomUuid()),
  // The summary reads the diary's entries and goals through adapters; it imports neither (AD3).
  weekEntriesProvider.overrideWith(
    (ref) => DiaryWeekEntries(ref.watch(entryRepositoryProvider)),
  ),
  weekGoalsProvider.overrideWith(
    (ref) => weekGoalsOf(ref.watch(dailyGoalsProvider)),
  ),
  summaryClockProvider.overrideWithValue(const SystemClock()),
  // Sync: the engine and the state store of the signed-in user, and the sign-out steps (FR-013).
  syncEngineProvider.overrideWith(
    (ref) => ref.watch(_syncEngineOfUserProvider),
  ),
  syncStateStoreProvider.overrideWith(
    (ref) => ref.watch(_syncStateStoreOfUserProvider),
  ),
  prepareSignOutProvider.overrideWith(
    (ref) => PrepareSignOut(
      runner: ref.watch(_syncEngineOfUserProvider) ?? const _NoSyncRunner(),
      sources: ref.watch(_syncSourcesProvider),
    ),
  ),
  wipeUserDataProvider.overrideWith((ref) {
    final store = ref.watch(_syncStateStoreOfUserProvider);
    if (store == null) throw StateError('Wiping needs a signed-in user.');
    return WipeUserData(sources: ref.watch(_syncSourcesProvider), state: store);
  }),
  // The Diary and the summary ask whether a day is on the device; a finished sync asks them again.
  dayHistoryProvider.overrideWith((ref) {
    ref.watch(_syncProgressProvider);
    final ensure = ref.watch(_ensureDaysProvider);
    return ensure == null
        ? const SignedOutHistory()
        : EnsureDaysDayHistory(ensure);
  }),
  // Deleting a meal moves all its entries, so the whole history must be on the phone first (R10).
  mealHistoryProvider.overrideWith((ref) {
    final store = ref.watch(_syncStateStoreOfUserProvider);
    if (store == null) return const SignedOutMealHistory();
    return BackfillMealHistory(
      store,
      BackfillHistory(
        sources: ref.watch(_syncSourcesProvider),
        api: ref.watch(syncApiProvider),
        state: store,
      ),
    );
  }),
  weekHistoryProvider.overrideWith((ref) {
    ref.watch(_syncProgressProvider);
    final ensure = ref.watch(_ensureDaysProvider);
    return ensure == null
        ? const SignedOutHistory()
        : EnsureDaysWeekHistory(ensure);
  }),
];

/// The six sources of the signed-in user, in the order a push sends them (FR-013). Empty while nobody
/// is signed in.
final _syncSourcesProvider = Provider<List<SyncSource>>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  final db = ref.watch(appDatabaseProvider);
  return [
    DriftMealsSyncSource(db, userId),
    DriftEntriesSyncSource(db, userId),
    DriftOwnProductsSyncSource(db, userId),
    DriftFavoritesSyncSource(db, userId),
    DriftRecentsSyncSource(db, userId),
    DriftGoalsSyncSource(db, userId),
  ];
});

final _syncStateStoreOfUserProvider = Provider<SyncStateStore?>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return DriftSyncStateStore(ref.watch(appDatabaseProvider), userId);
});

/// The server side of sync: the generated client behind the [SyncApi] port. An override point like the
/// other ports (AD9), so a test can plug in an in-memory server and still run the real engine wiring.
final syncApiProvider = Provider<SyncApi>(
  (ref) => ApiSync(ref.watch(restClientProvider).sync),
);

/// The sync engine of the signed-in user, started when it is first read and stopped when the user
/// changes or signs out (FR-013). Null while nobody is signed in.
final _syncEngineOfUserProvider = Provider<SyncEngine?>((ref) {
  final store = ref.watch(_syncStateStoreOfUserProvider);
  if (store == null) return null;
  final sources = ref.watch(_syncSourcesProvider);
  final api = ref.watch(syncApiProvider);
  const clock = SystemClock();
  final pull = PullPages(sources: sources, api: api, state: store);
  final engine = SyncEngine(
    sources: sources,
    cycle: RunSyncCycle(
      sources: sources,
      api: api,
      state: store,
      clock: clock,
      initialPull: InitialPull(state: store, pull: pull, clock: clock),
      pull: pull,
    ),
    backfill: BackfillHistory(sources: sources, api: api, state: store),
    scheduler: const TimerScheduler(),
  )..start();
  ref.onDispose(engine.dispose);
  return engine;
});

final _ensureDaysProvider = Provider<EnsureDays?>((ref) {
  final store = ref.watch(_syncStateStoreOfUserProvider);
  if (store == null) return null;
  return EnsureDays(
    sources: ref.watch(_syncSourcesProvider),
    api: ref.watch(syncApiProvider),
    state: store,
  );
});

/// Changes when a sync finishes or the backfill moves `historyFrom`, so a screen that showed "this day
/// is not on the device" asks again (FR-013).
final _syncProgressProvider = Provider<Object?>((ref) {
  final state = ref.watch(syncStateProvider).value;
  return (state?.lastSyncAt, state?.historyFrom, state?.historyComplete);
});

/// Stands in for the sync engine of a signed-out user in the sign-out steps: there is nothing to send.
class _NoSyncRunner implements SyncRunner {
  const _NoSyncRunner();

  @override
  Future<SyncOutcome> syncNow() async => SyncOutcome.ok;
}

/// The one device database, closed when the scope is disposed.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// The signed-in user's id, or null. Follows the auth status, so it changes on sign-in and sign-out.
final currentUserIdProvider = Provider<String?>((ref) {
  ref.watch(authStatusProvider);
  return ref.watch(authGatewayProvider).currentUserId;
});

/// Stands in for the reminders while nobody is signed in: none, and no write is kept (BR-001).
class _SignedOutReminders implements ReminderStore {
  const _SignedOutReminders();

  @override
  Stream<List<Reminder>> watch() => Stream.value(const []);

  @override
  Future<List<Reminder>> all() async => const [];

  @override
  Future<bool> add(Reminder reminder) async => false;

  @override
  Future<bool> remove(Reminder reminder) async => false;

  @override
  Future<bool> clear() async => false;
}

/// Stands in for the goals while nobody is signed in: none saved, every save refused (BR-001).
class _SignedOutGoals implements GoalsRepository {
  const _SignedOutGoals();

  @override
  Stream<GoalsLoad> watch() => Stream.value(const GoalsMissing());

  @override
  Future<GoalsSave> save(Goals goals) async => const GoalsNotSaved();
}

/// Stands in while nobody is signed in, so a screen that is still on its way out never reads or writes
/// another user's rows (BR-001). It has no data and refuses every save.
/// Stands in while nobody is signed in: no meals, nothing can be written.
class _SignedOutMeals implements MealRepository {
  const _SignedOutMeals();

  @override
  Stream<List<UserMeal>> watchMeals() => Stream.value(const []);

  @override
  Future<List<UserMeal>> meals() async => const [];

  @override
  Future<SaveResult> save(List<UserMeal> meals, DateTime now) async =>
      const SaveFailed();

  @override
  Future<SaveResult> delete({
    required Meal meal,
    required Meal moveTo,
    required DateTime now,
  }) async => const SaveFailed();
}

class _SignedOutEntries implements EntryRepository {
  const _SignedOutEntries();

  @override
  Stream<List<DiaryEntry>> watchDay(LocalDate date) => Stream.value(const []);

  @override
  Future<DiaryEntry?> findById(String id) async => null;

  @override
  Stream<List<DiaryEntry>> watchRange(LocalDate from, LocalDate to) =>
      Stream.value(const []);

  @override
  Future<SaveResult> save(DiaryEntry entry) async => const SaveFailed();

  @override
  Future<SaveResult> detachProduct(String productId, DateTime now) async =>
      const SaveFailed();

  @override
  Future<SaveResult> saveAll(List<DiaryEntry> entries) async =>
      const SaveFailed();
}

/// Stands in for the device products while nobody is signed in, like [_SignedOutEntries]: no data and
/// every save refused (BR-001).
class _SignedOutProducts implements LocalProducts {
  const _SignedOutProducts();

  @override
  Future<List<Product>> search(String query) async => const [];

  @override
  Future<List<Product>> byBarcode(String code) async => const [];

  @override
  Future<Product?> findOwn(String id) async => null;

  @override
  Future<bool> isDeletedOwn(String id) async => false;

  @override
  Future<List<Product>> ownWithBarcode(String code) async => const [];

  @override
  Future<LocalSave> saveOwn(Product product) async => const LocalSaveFailed();
}

/// Stands in for the Open Food Facts cache while nobody is signed in: it holds nothing and keeps nothing
/// (BR-001).
class _SignedOutOffCache implements OffProductCache {
  const _SignedOutOffCache();

  @override
  Future<void> saveAll(List<Product> products, {required DateTime now}) async {}

  @override
  Future<void> markLogged(Product product, {required DateTime now}) async {}

  @override
  Future<List<Product>> search(String query) async => const [];

  @override
  Future<Product?> byBarcode(String code) async => null;

  @override
  Future<void> clear() async {}
}

/// Stands in for the favorites while nobody is signed in: no data, every change refused (BR-001).
class _SignedOutFavorites implements FavoritesStore {
  const _SignedOutFavorites();

  @override
  Stream<List<Product>> watchFavorites() => Stream.value(const []);

  @override
  Stream<bool> watchIsFavorite(String key) => Stream.value(false);

  @override
  Future<FavoriteToggle> toggle(
    Product product, {
    required String id,
    required DateTime now,
  }) async => FavoriteToggle.notSaved;
}

/// Stands in for the recents while nobody is signed in: no data, every record refused (BR-001).
class _SignedOutRecents implements RecentsStore {
  const _SignedOutRecents();

  @override
  Stream<List<RecentProduct>> watchRecents() => Stream.value(const []);

  @override
  Future<RecentSave> record(
    Product product, {
    required double quantity,
    required RecentUnit unit,
    required DateTime now,
    required int limit,
  }) async => const RecentNotSaved();
}

/// The current [AuthStatus], starting with the restored session and then following changes.
final authStatusProvider = StreamProvider<AuthStatus>((ref) async* {
  final gateway = ref.watch(authGatewayProvider);
  yield gateway.current;
  yield* gateway.status;
});

final dioProvider = Provider<Dio>(
  (ref) => createApiDio(
    ref.watch(authGatewayProvider),
    baseUrl: AppConfig.apiBaseUrl,
    // A deleted account found by any call gets the same reaction as one found by sync (FR-016).
    onAccountDeleted: () => unawaited(ref.read(accountGoneProvider).handle()),
  ),
);

final restClientProvider = Provider<RestClient>(
  (ref) => RestClient(ref.watch(dioProvider)),
);

/// [GoalsStatus] for the route guard. The goals are on the device, so saved goals are known at once. With
/// none saved the first pull of the account decides: it may bring them (a new phone), so the status is
/// unknown while it runs, unavailable when it failed, and missing only once it has finished (BP-006).
final goalsStatusProvider = Provider<GoalsStatus>((ref) {
  final auth = ref.watch(authStatusProvider).value;
  if (auth != AuthStatus.signedIn) return GoalsStatus.unknown;
  final goals = ref.watch(goalsProvider);
  if (goals.isLoading && !goals.hasValue) return GoalsStatus.unknown;
  if (goals.value is GoalsFound) return GoalsStatus.saved;
  final state = ref.watch(syncStateProvider).value;
  if (state == null) return GoalsStatus.unknown;
  if (state.initialPullDone) return GoalsStatus.missing;
  final status = ref.watch(syncStatusProvider).value;
  final failed = status != null && !status.syncing && status.problem != null;
  return failed ? GoalsStatus.unavailable : GoalsStatus.unknown;
});
