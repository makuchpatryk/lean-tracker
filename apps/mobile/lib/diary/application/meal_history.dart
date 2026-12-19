/// Makes sure every diary entry of the user is on this device. Declared here, implemented by `app/` with
/// the sync module (ARCHITECTURE AD3, AD4): the diary does not know it is synced.
///
/// Deleting a meal moves its entries, and only the entries on the phone can be moved: a phone that has
/// not fetched the whole history yet would leave the older ones behind (R10).
abstract interface class MealHistory {
  /// True when the whole history is on the device, after fetching what was missing. False when it could
  /// not be completed (no network, a failed call, nobody signed in).
  Future<bool> ensureComplete();
}
