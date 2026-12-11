import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/add_reminder.dart';
import '../domain/reminder.dart';
import '../domain/reminder_text.dart';
import 'reminders_providers.dart';

/// The "Reminders" block of the Settings screen (FR-012, BP-007): up to three daily times, added through a
/// time picker, removed one by one. It asks for the notification permission at the first add and says so
/// when the permission is missing, with a button to the system settings.
class RemindersSection extends ConsumerStatefulWidget {
  const RemindersSection({super.key});

  @override
  ConsumerState<RemindersSection> createState() => _RemindersSectionState();
}

class _RemindersSectionState extends ConsumerState<RemindersSection>
    with WidgetsBindingObserver {
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A permission granted in the system settings shows up here without a new setup (BP-007).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    ref.invalidate(reminderPermissionProvider);
    // The scheduler follows the permission and the zone again.
    ref.read(rescheduleRemindersProvider)();
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null || !mounted) return;
    final reminder = Reminder(picked.hour * 60 + picked.minute);
    final result = await ref.read(addReminderProvider)(reminder);
    if (!mounted) return;
    ref.invalidate(reminderPermissionProvider);
    setState(() {
      _message = switch (result) {
        ReminderAdded() => null,
        ReminderLimitReached() => l10n.remindersLimit,
        ReminderDuplicate() => l10n.remindersDuplicate,
        ReminderNotSaved() => l10n.remindersNotSaved,
      };
    });
  }

  Future<void> _remove(Reminder reminder) async {
    final l10n = AppLocalizations.of(context);
    final removed = await ref.read(removeReminderProvider)(reminder);
    if (!mounted) return;
    setState(() => _message = removed ? null : l10n.remindersNotSaved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final reminders = ref.watch(remindersProvider).value ?? const <Reminder>[];
    final permission = ref.watch(reminderPermissionProvider).value;
    final atLimit = reminders.length >= maxReminders;
    final materials = MaterialLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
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
              l10n.settingsReminders,
              style: nunito(14, AppWeights.bold, color: palette.primary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.remindersHint,
            style: nunito(14, AppWeights.regular, color: palette.muted),
          ),
          if (reminders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.remindersEmpty,
                style: nunito(15, AppWeights.regular, color: palette.muted),
              ),
            ),
          for (final reminder in reminders)
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.touchTarget,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      materials.formatTimeOfDay(
                        TimeOfDay(hour: reminder.hour, minute: reminder.minute),
                      ),
                      style: nunito(
                        15,
                        AppWeights.semiBold,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.remindersRemove,
                    onPressed: () => _remove(reminder),
                    icon: const Icon(Icons.delete_outline),
                    color: palette.ink,
                    constraints: const BoxConstraints.tightFor(
                      width: AppSpacing.touchTarget,
                      height: AppSpacing.touchTarget,
                    ),
                  ),
                ],
              ),
            ),
          if (atLimit)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                l10n.remindersLimit,
                style: nunito(14, AppWeights.regular, color: palette.muted),
              ),
            ),
          if (_message case final message?)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                message,
                style: nunito(14, AppWeights.regular, color: palette.ink),
              ),
            ),
          if (permission == NotificationPermission.denied) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                l10n.remindersPermissionMissing,
                style: nunito(14, AppWeights.regular, color: palette.ink),
              ),
            ),
            SecondaryButton(
              label: l10n.remindersOpenSettings,
              onPressed: () => ref.read(openNotificationSettingsProvider)(),
            ),
            const SizedBox(height: 8),
          ],
          SecondaryButton(
            label: l10n.remindersAdd,
            onPressed: atLimit ? null : _add,
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
