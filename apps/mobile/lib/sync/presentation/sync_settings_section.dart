import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/sync_outcome.dart';
import 'sync_providers.dart';

/// The sync block of Settings: when the last sync was, what went wrong, and "Sync now" (FR-013).
class SyncSettingsSection extends ConsumerWidget {
  const SyncSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final state = ref.watch(syncStateProvider).value;
    final status = ref.watch(syncStatusProvider).value;
    final syncing = status?.syncing ?? false;
    final failed = state?.failedCount ?? 0;
    final lastSyncAt = state?.lastSyncAt;
    final problem = status?.problem;

    final lastSync = lastSyncAt == null
        ? l10n.syncNeverSynced
        : l10n.syncLastSync(
            DateFormat.yMd(
              l10n.localeName,
            ).add_Hm().format(lastSyncAt.toLocal()),
          );
    final problemText = switch (problem) {
      SyncOutcome.offline => l10n.syncProblemOffline,
      SyncOutcome.failed => l10n.syncProblemFailed,
      SyncOutcome.unauthorized => l10n.syncProblemUnauthorized,
      SyncOutcome.accountDeleted => l10n.syncProblemUnauthorized,
      SyncOutcome.ok || null => null,
    };

    Widget note(String text, {Color? color}) => Padding(
      padding: const EdgeInsets.only(bottom: 4, right: 8),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: nunito(14, AppWeights.regular, color: color ?? palette.muted),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.syncTitle,
              style: nunito(14, AppWeights.bold, color: palette.primary),
            ),
          ),
          const SizedBox(height: 8),
          note(lastSync),
          if (failed > 0)
            note(l10n.syncFailedChanges(failed), color: palette.error),
          if (problemText != null) note(problemText, color: palette.error),
          const SizedBox(height: 4),
          SecondaryButton(
            label: syncing ? l10n.syncInProgress : l10n.syncNow,
            onPressed: syncing
                ? null
                : () => ref.read(syncEngineProvider)?.syncNow(),
          ),
        ],
      ),
    );
  }
}
