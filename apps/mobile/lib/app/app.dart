import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth.dart';
import '../diary/diary.dart';
import '../l10n/app_localizations.dart';
import '../reminders/reminders.dart';
import '../sync/sync.dart';
import '../ui/theme.dart';
import 'account_gone.dart';
import 'providers.dart';
import 'router.dart';

/// Root widget: DESIGN themes that follow the system light or dark setting, PL and EN text from ARB
/// files with English as the fallback (FR-017).
class LeanTrackerApp extends ConsumerWidget {
  const LeanTrackerApp({super.key});

  static const supportedLocales = [Locale('en'), Locale('pl')];

  /// Shows a message that belongs to no screen (a sign-in link that failed).
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _SyncLifecycle(
      child: MaterialApp.router(
        routerConfig: ref.watch(routerProvider),
        scaffoldMessengerKey: messengerKey,
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        theme: lightTheme(),
        darkTheme: darkTheme(),
        themeMode: ThemeMode.system,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: supportedLocales,
        // A system language other than Polish or English falls back to English (FR-017).
        localeResolutionCallback: (locale, supported) => supported.firstWhere(
          (s) => s.languageCode == locale?.languageCode,
          orElse: () => const Locale('en'),
        ),
      ),
    );
  }
}

/// Starts the sync engine of the signed-in user as soon as the app runs, and tells it when the app goes
/// to the background and comes back: it retries only in the foreground and syncs on resume (FR-013).
class _SyncLifecycle extends ConsumerStatefulWidget {
  const _SyncLifecycle({required this.child});

  final Widget child;

  @override
  ConsumerState<_SyncLifecycle> createState() => _SyncLifecycleState();
}

class _SyncLifecycleState extends ConsumerState<_SyncLifecycle> {
  late final AppLifecycleListener _listener;
  StreamSubscription<void>? _accountGone;
  StreamSubscription<AuthFailure>? _linkFailures;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onStateChange: (state) {
        final foreground = state == AppLifecycleState.resumed;
        ref.read(syncEngineProvider)?.setForeground(foreground: foreground);
        // Reminders follow the permission, the zone and the language, which can change while the app was
        // away (FR-012).
        if (foreground) {
          unawaited(ref.read(rescheduleRemindersProvider)());
          // The day may have changed while the app was away (BR-004).
          ref.read(selectedDateProvider.notifier).followToday();
        }
      },
    );
    // The reminders of the user who is signed in at start are scheduled too (FR-012).
    if (ref.read(currentUserIdProvider) != null) {
      unawaited(ref.read(rescheduleRemindersProvider)());
    }
    // The gateway reports a session whose user was deleted elsewhere (FR-016).
    _accountGone = ref
        .read(authGatewayProvider)
        .accountGone
        .listen((_) => ref.read(accountGoneProvider).handle());
    // A used or expired sign-in link says so on whatever screen the user is; nothing else changes.
    _linkFailures = ref.read(authGatewayProvider).linkFailures.listen((
      failure,
    ) {
      final messenger = LeanTrackerApp.messengerKey.currentState;
      if (messenger == null || !messenger.mounted) return;
      final l10n = AppLocalizations.of(messenger.context);
      messenger.showSnackBar(
        SnackBar(content: Text(authFailureText(l10n, failure))),
      );
    });
  }

  @override
  void dispose() {
    unawaited(_accountGone?.cancel());
    unawaited(_linkFailures?.cancel());
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reading the engine creates and starts it for the signed-in user; it stays alive while watched.
    ref.watch(syncEngineProvider);
    // Sync reports a deleted account by its status: the same reaction (FR-016).
    ref.listen(syncStatusProvider, (_, next) {
      if (next.value?.problem == SyncOutcome.accountDeleted) {
        unawaited(ref.read(accountGoneProvider).handle());
      }
    });
    // The reminders of a new user are scheduled when the user changes (FR-012).
    ref.listen(currentUserIdProvider, (_, userId) {
      if (userId != null) unawaited(ref.read(rescheduleRemindersProvider)());
    });
    return widget.child;
  }
}
