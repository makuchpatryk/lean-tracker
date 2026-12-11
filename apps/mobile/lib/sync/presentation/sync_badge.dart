import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import 'sync_providers.dart';

/// Puts the sync indicator on [child], the icon of the Settings tab: a dot while changes wait to be
/// sent, a `!` when there is a sync problem, nothing when all is sent (FR-013). Screen readers get the
/// meaning as text.
class SyncBadge extends ConsumerWidget {
  const SyncBadge({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final indicator = ref.watch(syncIndicatorProvider);
    if (indicator == SyncIndicator.none) return child;
    final l10n = AppLocalizations.of(context);
    final pending = ref.watch(pendingChangesProvider).value ?? 0;
    final isError = indicator == SyncIndicator.error;
    return Semantics(
      label: isError ? l10n.syncBadgeError : l10n.syncBadgePending(pending),
      child: ExcludeSemantics(
        child: Badge(
          label: isError ? const Text('!') : null,
          smallSize: 8,
          child: child,
        ),
      ),
    );
  }
}
