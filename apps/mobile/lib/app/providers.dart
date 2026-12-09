import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../auth/auth.dart';
import '../diary/diary.dart';
import '../gen/rest_client.dart';
import '../kernel/clock.dart';
import '../kernel/local_date.dart';
import '../kernel/uuid.dart';
import '../products/products.dart';
import '../settings/settings.dart';
import '../summary/summary.dart';
import 'config.dart';
import 'database.dart';
import 'http_client.dart';
import 'product_adapters.dart';
import 'route_guard.dart';
import 'summary_adapters.dart';

/// Riverpod providers of the composition root (ARCHITECTURE AD9). The modules declare the providers
/// their screens need; this file plugs in the real adapters and derives what the router watches.

/// The real adapters, for the root `ProviderScope`. Tests build their own list with fakes.
List<Override> appOverrides() => [
  authGatewayProvider.overrideWith((ref) {
    final gateway = SupabaseAuthGateway(
      Supabase.instance.client.auth,
      AppConfig.authCallbackUrl,
    );
    ref.onDispose(gateway.dispose);
    return gateway;
  }),
  // The goals are cached on the device for the signed-in user, so the Diary opens offline (BR-014).
  goalsRepositoryProvider.overrideWith((ref) {
    final api = ApiGoalsRepository(ref.watch(restClientProvider).settings);
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return api;
    return CachingGoalsRepository(
      api,
      DriftGoalsCache(ref.watch(appDatabaseProvider)),
      userId,
    );
  }),
  // Rebuilt when the user changes, so a new user never reads the previous user's scope (BR-001).
  entryRepositoryProvider.overrideWith((ref) {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const _SignedOutEntries();
    return DriftEntryRepository(ref.watch(appDatabaseProvider), userId);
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
  productsApiProvider.overrideWith(
    (ref) => ApiProducts(ref.watch(restClientProvider).products),
  ),
  productsClockProvider.overrideWithValue(const SystemClock()),
  productsUuidProvider.overrideWithValue(RandomUuid()),
  scannerViewBuilderProvider.overrideWithValue(cameraScannerView),
  openSystemSettingsProvider.overrideWithValue(openAppSettings),
  entryProductCreatorProvider.overrideWith(
    (ref) => ProductsEntryCreator(ref.watch(productFromEntryProvider)),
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
      GoalsMissing() || GoalsUnavailable() || null => null,
    };
  }),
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
];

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

/// Stands in while nobody is signed in, so a screen that is still on its way out never reads or writes
/// another user's rows (BR-001). It has no data and refuses every save.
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
  Future<List<Product>> ownWithBarcode(String code) async => const [];

  @override
  Future<LocalSave> saveOwn(Product product) async => const LocalSaveFailed();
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
  ),
);

final restClientProvider = Provider<RestClient>(
  (ref) => RestClient(ref.watch(dioProvider)),
);

/// [GoalsStatus] for the route guard. Unknown until the user is signed in and the goals loaded. The
/// goals are loaded again whenever the auth status changes, so signing out and in as someone else
/// never shows the previous user's goals.
final goalsStatusProvider = Provider<GoalsStatus>((ref) {
  ref.listen(authStatusProvider, (previous, next) {
    if (previous?.value != next.value) ref.invalidate(goalsProvider);
  });
  final auth = ref.watch(authStatusProvider).value;
  if (auth != AuthStatus.signedIn) return GoalsStatus.unknown;
  final goals = ref.watch(goalsProvider);
  if (goals.isLoading && !goals.hasValue) return GoalsStatus.unknown;
  return switch (goals.value) {
    GoalsFound() => GoalsStatus.saved,
    GoalsMissing() => GoalsStatus.missing,
    GoalsUnavailable() || null => GoalsStatus.unavailable,
  };
});
