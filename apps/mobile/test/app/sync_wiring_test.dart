import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/app/providers.dart';
import 'package:lean_tracker/auth/auth.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entry_repository.dart';
import 'package:lean_tracker/sync/sync.dart';

import '../support/diary_samples.dart';
import '../support/fakes.dart';
import '../sync/application/fakes.dart' show Json;
import '../sync/support/fake_sync_server.dart';

/// A server that takes pushes and has nothing to give back, so a user never pulls another user's rows
/// through the one fake that all users of the test share.
class _PushOnlyServer extends FakeSyncServer {
  @override
  Future<ApiResult<PullPage>> pull({
    required int cursor,
    String? entriesFrom,
  }) async =>
      ApiOk(PullPage(changes: const {}, nextCursor: cursor, hasMore: false));
}

void main() {
  late AppDatabase db;
  late FakeAuthGateway gateway;
  late _PushOnlyServer server;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    gateway = FakeAuthGateway(
      initial: AuthStatus.signedIn,
      currentUserId: 'u1',
    );
    server = _PushOnlyServer();
    // One unsent entry per user, saved the way the app saves it.
    await DriftEntryRepository(db, 'u1').save(entryOf(id: 'e-u1'));
    await DriftEntryRepository(db, 'u2').save(entryOf(id: 'e-u2'));
    container = ProviderContainer(
      overrides: [
        // The real wiring, except the Supabase gateway: a provider can be overridden once per container.
        ...appOverrides().where((o) => o.origin != authGatewayProvider),
        appDatabaseProvider.overrideWithValue(db),
        authGatewayProvider.overrideWithValue(gateway),
        syncApiProvider.overrideWithValue(server),
      ],
    );
    // Keeps the engine and the user id alive between the steps, as the running app does (the router
    // watches the auth status and the user id).
    container.listen(syncEngineProvider, (_, _) {});
    container.listen(authStatusProvider, (_, _) {});
    container.listen(currentUserIdProvider, (_, _) {});
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> signIn(String? userId) async {
    gateway.currentUserId = userId;
    gateway.emit(userId == null ? AuthStatus.signedOut : AuthStatus.signedIn);
    await pumpEventQueue();
  }

  List<String> pushedEntryIds(int push) => [
    for (final e in server.pushes[push]['entries'] ?? const <Json>[])
      e['id']! as String,
  ];

  test('the sync engine follows the signed-in user', () async {
    await container.read(syncEngineProvider)!.syncNow();
    expect(server.pushes, hasLength(1));
    expect(pushedEntryIds(0), ['e-u1']);

    await signIn(null);
    final callsWhileSignedOut = server.pushes.length + server.pulls.length;

    expect(container.read(syncEngineProvider), isNull);
    expect(server.pushes.length + server.pulls.length, callsWhileSignedOut);
    expect(await db.select(db.diaryEntries).get(), hasLength(2));

    await signIn('u2');
    await container.read(syncEngineProvider)!.syncNow();

    expect(server.pushes, hasLength(2));
    expect(pushedEntryIds(1), ['e-u2']);

    await signIn('u1');
    final engine = container.read(syncEngineProvider)!;
    await engine.syncNow();

    expect(server.pushes, hasLength(2), reason: 'nothing is sent twice');
    expect(engine.currentStatus.problem, isNull);
    final rows = await db.select(db.diaryEntries).get();
    expect(rows.map((r) => r.pending), everyElement(isFalse));
  });
}
