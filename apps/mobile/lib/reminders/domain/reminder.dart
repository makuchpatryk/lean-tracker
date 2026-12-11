/// At most this many daily reminders per phone (FR-012, BR-017).
const maxReminders = 3;

/// A daily reminder: a time of day on this phone, in local time (FR-012). It has no date and no zone;
/// the system turns it into a notification at that wall-clock time every day.
final class Reminder implements Comparable<Reminder> {
  const Reminder(this.minutesOfDay)
    : assert(
        minutesOfDay >= 0 && minutesOfDay < _minutesPerDay,
        'minutesOfDay must be 0-1439',
      );

  /// A reminder from a stored value, or null when the value is outside 0-1439. The database is an
  /// untrusted boundary (CODE_QUALITY: boundaries).
  static Reminder? tryFromMinutes(int minutes) =>
      minutes >= 0 && minutes < _minutesPerDay ? Reminder(minutes) : null;

  static const _minutesPerDay = 24 * 60;

  /// Minutes since local midnight, 0-1439.
  final int minutesOfDay;

  int get hour => minutesOfDay ~/ 60;

  int get minute => minutesOfDay % 60;

  @override
  int compareTo(Reminder other) => minutesOfDay.compareTo(other.minutesOfDay);

  @override
  bool operator ==(Object other) =>
      other is Reminder && other.minutesOfDay == minutesOfDay;

  @override
  int get hashCode => minutesOfDay.hashCode;

  @override
  String toString() => 'Reminder($hour:${minute.toString().padLeft(2, '0')})';
}

/// Whether a new reminder may join the existing ones.
enum AddVerdict {
  allowed,

  /// There are [maxReminders] already (FR-012: the fourth is refused).
  limitReached,

  /// That time is set already; a second one would fire two notifications at once.
  duplicate,
}

/// Decides whether [candidate] may be added to [existing]. The limit is checked first.
AddVerdict judgeAdd(List<Reminder> existing, Reminder candidate) {
  if (existing.length >= maxReminders) return AddVerdict.limitReached;
  if (existing.contains(candidate)) return AddVerdict.duplicate;
  return AddVerdict.allowed;
}
