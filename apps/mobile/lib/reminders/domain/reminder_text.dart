/// The words of the notification. The same for every reminder (BR-017); the caller picks the language of
/// the phone, so the domain holds no text of its own (CODE_QUALITY: UI text lives in ARB).
final class ReminderText {
  const ReminderText({required this.title, required this.body});

  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is ReminderText && other.title == title && other.body == body;

  @override
  int get hashCode => Object.hash(title, body);
}

/// Whether the system lets the app show notifications.
enum NotificationPermission { granted, denied }
