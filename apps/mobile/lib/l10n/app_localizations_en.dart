// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Lean Tracker';

  @override
  String get loginTagline => 'Log meals fast and calmly.';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password (min. 8 characters)';

  @override
  String get forgotPasswordLink => 'Forgot your password?';

  @override
  String get signInButton => 'Sign in';

  @override
  String get signUpButton => 'Sign up';

  @override
  String get noAccountPrompt => 'Don\'t have an account?';

  @override
  String get signUpTitle => 'Create account';

  @override
  String get repeatPasswordLabel => 'Repeat password';

  @override
  String get createAccountButton => 'Create account';

  @override
  String get errorPasswordsDoNotMatch => 'Passwords do not match.';

  @override
  String get orDivider => 'or';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get continueWithApple => 'Continue with Apple';

  @override
  String get errorInvalidEmail => 'Enter a valid email address.';

  @override
  String get errorPasswordTooShort =>
      'Password must have at least 8 characters.';

  @override
  String get errorEmailTaken => 'This email is already registered.';

  @override
  String get errorNoConnection => 'No connection. Try again.';

  @override
  String get errorSocialSignIn => 'Sign-in failed. Try again.';

  @override
  String get errorWrongCredentials => 'Wrong email or password.';

  @override
  String get errorEmailNotConfirmed =>
      'Confirm your email first. Check your inbox.';

  @override
  String get errorUnknown => 'Something went wrong. Try again.';

  @override
  String get checkEmailTitle => 'Check your email';

  @override
  String get checkEmailBody =>
      'Check your email to confirm your account. Open the link on this phone.';

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get resetTitle => 'Reset password';

  @override
  String get resetBody =>
      'Enter your email. We will send a link to set a new password.';

  @override
  String get resetSend => 'Send link';

  @override
  String get resetSent => 'Check your email to reset your password.';

  @override
  String get newPasswordTitle => 'Set a new password';

  @override
  String get newPasswordSave => 'Save password';

  @override
  String get goalsTitle => 'Your daily goals';

  @override
  String get goalsSubtitle =>
      'Enter them manually. You can change them later in settings.';

  @override
  String get goalsMascot => 'I\'m Blueberry. Let\'s start with your goals.';

  @override
  String get goalKcalLabel => 'Energy (500–10000)';

  @override
  String get goalProteinLabel => 'Protein (0–1000)';

  @override
  String get goalFatLabel => 'Fat (0–1000)';

  @override
  String get goalCarbsLabel => 'Carbohydrates (0–1000)';

  @override
  String get goalMacrosHint =>
      'Protein, fat and carbohydrates fill in from your kcal (20% / 30% / 50% of the energy). Change any of them.';

  @override
  String get unitKcal => 'kcal';

  @override
  String get unitGram => 'g';

  @override
  String get goalsSaveAndContinue => 'Save and go to diary';

  @override
  String get goalsSave => 'Save';

  @override
  String get errorKcalRange => 'Enter a value from 500 to 10000.';

  @override
  String get errorMacroRange => 'Enter a value from 0 to 1000.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGoals => 'Goals';

  @override
  String get settingsEnergy => 'Energy';

  @override
  String get settingsMacros => 'Protein / fat / carbs';

  @override
  String get settingsLanguageTheme => 'Language and theme';

  @override
  String get settingsFollowsSystem => 'Follows system settings.';

  @override
  String get signOut => 'Sign out';

  @override
  String get navDiary => 'Diary';

  @override
  String get navSettings => 'Settings';

  @override
  String get retry => 'Try again';

  @override
  String get mascotLabel => 'Blueberry, the app mascot.';

  @override
  String get settingsEditGoals => 'Edit goals';

  @override
  String get diaryKcalLeft => 'kcal left';

  @override
  String get diaryEaten => 'Eaten';

  @override
  String diaryOfGoal(String goal) {
    return 'of $goal kcal';
  }

  @override
  String get macroProtein => 'Protein';

  @override
  String get macroFat => 'Fat';

  @override
  String get macroCarbs => 'Carbs';

  @override
  String macroOfGoal(String value, String goal) {
    return '$value / $goal g';
  }

  @override
  String get mealBreakfast => 'Breakfast';

  @override
  String get mealLunch => 'Lunch';

  @override
  String get mealDinner => 'Dinner';

  @override
  String get mealsTitle => 'Meals';

  @override
  String get settingsMeals => 'Meals';

  @override
  String get mealsAdd => 'Add meal';

  @override
  String get mealsRename => 'Rename meal';

  @override
  String get mealsDelete => 'Delete meal';

  @override
  String get mealsReorder => 'Drag to change the order';

  @override
  String get mealNameLabel => 'Meal name';

  @override
  String get mealNameError => 'Enter a name of 1 to 40 characters.';

  @override
  String get mealsLimit => 'You can have up to 10 meals.';

  @override
  String get mealsNotSaved => 'Could not save the meals.';

  @override
  String get mealsHistoryUnavailable =>
      'Could not load your whole history, so the meal was not deleted. Check your connection and try again.';

  @override
  String get mealsFetchingHistory => 'Loading your history…';

  @override
  String mealDeleteTitle(String meal) {
    return 'Delete $meal?';
  }

  @override
  String get mealDeleteMoveTo => 'Its entries move to:';

  @override
  String get mealSecondBreakfast => 'Second breakfast';

  @override
  String get mealSnack => 'Afternoon snack';

  @override
  String mealSummary(String kcal, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$kcal kcal · $_temp0';
  }

  @override
  String get noEntries => 'No entries';

  @override
  String get mealKcalLabel => 'kcal in this meal';

  @override
  String entryLine(String quantity, String protein, String fat, String carbs) {
    return '$quantity · P $protein · F $fat · C $carbs';
  }

  @override
  String get addProduct => 'Add product';

  @override
  String addTo(String meal) {
    return 'Add to: $meal';
  }

  @override
  String per100(String kcal, String unit) {
    return '$kcal kcal / 100 $unit';
  }

  @override
  String servingInfo(String size, String unit) {
    return 'serving $size $unit';
  }

  @override
  String unitServingWithSize(String size, String unit) {
    return 'serving ($size $unit)';
  }

  @override
  String get unitMl => 'ml';

  @override
  String get quantityTitle => 'Quantity';

  @override
  String get quantityLabel => 'Quantity';

  @override
  String get mealLabel => 'Meal';

  @override
  String get dateLabel => 'Date';

  @override
  String get save => 'Save';

  @override
  String get errorQuantityRange => 'Enter a quantity from 0.1 to 10000.';

  @override
  String get errorEntryNotSaved => 'Could not save entry.';

  @override
  String get deleteEntry => 'Delete entry';

  @override
  String get deleteEntryQuestion => 'Delete this entry?';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get a11yPreviousDay => 'Previous day';

  @override
  String get a11yNextDay => 'Next day';

  @override
  String get a11yPickDate => 'Pick a date';

  @override
  String a11yAddToMeal(String meal) {
    return 'Add entry to $meal';
  }

  @override
  String get a11yDecrease => 'Decrease quantity';

  @override
  String get a11yIncrease => 'Increase quantity';

  @override
  String get a11yNegative => 'minus';

  @override
  String get productsSearchLabel => 'Search products';

  @override
  String get productsScan => 'Scan barcode';

  @override
  String get productsNoResults => 'No products found';

  @override
  String get productsAddOwn => 'Add product';

  @override
  String get productsOfflineResults =>
      'No connection: showing only products stored on this device.';

  @override
  String get productsOffUnavailable =>
      'Results from Open Food Facts are temporarily unavailable.';

  @override
  String get productsSearchingOnline => 'Searching online…';

  @override
  String get productsMine => 'Your product';

  @override
  String get productsShared => 'Shared';

  @override
  String get productsEditProduct => 'Edit product';

  @override
  String get scanTitle => 'Scan barcode';

  @override
  String get scanPermissionDenied =>
      'Camera access is off. Allow it in the system settings to scan barcodes.';

  @override
  String get scanOpenSettings => 'Open settings';

  @override
  String get scanCameraUnavailable => 'The camera is not available.';

  @override
  String get scanLookingUp => 'Looking up the product…';

  @override
  String get scanOfflineUnavailable =>
      'No connection, and this product is not stored on this device.';

  @override
  String scanNotFound(String barcode) {
    return 'No product has the barcode $barcode.';
  }

  @override
  String get scanPickTitle => 'Pick the product';

  @override
  String get scanSearchByName => 'Search by name';

  @override
  String get productFormNewTitle => 'New product';

  @override
  String get productFormValuesTitle => 'Edit values';

  @override
  String get productEditValues => 'Edit values';

  @override
  String get productFormEditTitle => 'Edit product';

  @override
  String get productNameLabel => 'Name';

  @override
  String get productNameOptionalLabel => 'Name (optional)';

  @override
  String get productBrandLabel => 'Brand (optional)';

  @override
  String get productBarcodeLabel => 'Barcode (optional)';

  @override
  String get productKcalLabel => 'Energy per 100 (kcal)';

  @override
  String get productProteinLabel => 'Protein per 100 (g)';

  @override
  String get productFatLabel => 'Fat per 100 (g)';

  @override
  String get productCarbsLabel => 'Carbohydrates per 100 (g)';

  @override
  String get productPer100g => 'per 100 g';

  @override
  String get productPer100ml => 'per 100 ml';

  @override
  String get productShare => 'Share with other users';

  @override
  String get productShareHint =>
      'Others can find it by name or barcode. You can turn this off any time.';

  @override
  String get productSaveAsProduct => 'Save as a product';

  @override
  String get productSaveAsProductHint =>
      'Needs a name. Leave it off to log the values once, with or without a name.';

  @override
  String get productUnnamed => 'Unnamed';

  @override
  String get productScanBarcode => 'Scan barcode with the camera';

  @override
  String get productRescanBarcode => 'Scan again';

  @override
  String get productRemoveBarcode => 'Remove barcode';

  @override
  String productBarcodeSemantics(String code) {
    return 'Barcode $code';
  }

  @override
  String get productSave => 'Save product';

  @override
  String get productContinue => 'Continue';

  @override
  String get productDelete => 'Delete product';

  @override
  String get productDeleteQuestion =>
      'Delete this product? Entries you already logged stay as they are.';

  @override
  String get productNotSaved => 'Could not save the product.';

  @override
  String get productErrorName => 'Enter a name of 1 to 120 characters.';

  @override
  String get productErrorBrand => 'The brand can have up to 80 characters.';

  @override
  String get productErrorBarcode => 'Enter 8 to 13 digits.';

  @override
  String get productErrorDuplicateBarcode =>
      'You already have a product with this barcode.';

  @override
  String get productErrorKcal => 'Enter kcal from 0 to 9999.';

  @override
  String get productErrorMacro => 'Enter a value from 0 to 100.';

  @override
  String get productErrorServing => 'Enter a size from 0.1 to 10000.';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutOffAttribution =>
      'Food data comes from Open Food Facts (openfoodfacts.org), made available under the Open Database License (ODbL). Individual contents are under the Database Contents License.';

  @override
  String get settingsAbout => 'About and data sources';

  @override
  String get copyMeal => 'Copy';

  @override
  String get copyMealTitle => 'Copy meal';

  @override
  String copySource(String meal, String date) {
    return 'From: $meal, $date';
  }

  @override
  String get copyTargetMealLabel => 'To meal';

  @override
  String get copyTargetDateLabel => 'To date';

  @override
  String copyEntriesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copy $count entries',
      one: 'Copy 1 entry',
    );
    return '$_temp0';
  }

  @override
  String copyConfirmTitle(String meal) {
    return 'Copy to $meal?';
  }

  @override
  String copyConfirmBody(int count, String kcal, String meal, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0 ($kcal kcal) will be added to $meal on $date. Existing entries stay.';
  }

  @override
  String get errorCopyNotSaved =>
      'Couldn\'t copy the meal. Nothing was changed.';

  @override
  String get errorCopyEmpty => 'This meal has no entries to copy.';

  @override
  String get tabSearch => 'Search';

  @override
  String get tabFavorites => 'Favorites';

  @override
  String get tabRecents => 'Recents';

  @override
  String get favoritesEmpty => 'No favorites yet';

  @override
  String get recentsEmpty => 'No recent products';

  @override
  String get favoriteAdd => 'Add to favorites';

  @override
  String get favoriteRemove => 'Remove from favorites';

  @override
  String get errorFavoriteNotSaved => 'Couldn\'t update favorites.';

  @override
  String get navSummary => 'Summary';

  @override
  String get summaryTitle => 'Last 7 days';

  @override
  String summaryGoalLine(String kcal) {
    return 'Goal $kcal kcal';
  }

  @override
  String get summaryAverageLabel => 'Average (days with entries)';

  @override
  String get summaryNoAverage => '—';

  @override
  String get summaryOverGoalNote => 'Brown bars are above the goal';

  @override
  String get summaryMacrosTitle => 'Average macros per day';

  @override
  String summaryMacroAverage(String value, String goal) {
    return '$value / $goal g';
  }

  @override
  String summaryChartDay(String day, String kcal) {
    return '$day: $kcal kcal';
  }

  @override
  String summaryChartLabel(String goal, String days) {
    return 'Calories per day, last 7 days. Goal $goal kcal. $days';
  }

  @override
  String get diaryDayOffline =>
      'No connection — this day is not on the device yet';

  @override
  String get summaryWeekOffline =>
      'No connection — this week is not on the device yet';

  @override
  String get syncTitle => 'Synchronization';

  @override
  String syncLastSync(String time) {
    return 'Last sync: $time';
  }

  @override
  String get syncNeverSynced => 'Last sync: not yet';

  @override
  String syncFailedChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Could not sync $count changes',
      one: 'Could not sync $count change',
    );
    return '$_temp0';
  }

  @override
  String get syncProblemOffline =>
      'No connection. Changes are sent when it is back.';

  @override
  String get syncProblemFailed => 'Sync failed. The app will try again.';

  @override
  String get syncProblemUnauthorized =>
      'Your session has expired. Sign in again to sync.';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncInProgress => 'Syncing…';

  @override
  String syncBadgePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes not sent yet',
      one: '$count change not sent yet',
    );
    return '$_temp0';
  }

  @override
  String get syncBadgeError => 'Sync problem';

  @override
  String get signOutUnsentTitle => 'Unsent changes';

  @override
  String signOutUnsentMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You have $count unsent changes. Signing out without sync will delete them.',
      one:
          'You have $count unsent change. Signing out without sync will delete it.',
    );
    return '$_temp0';
  }

  @override
  String get signOutAnyway => 'Sign out anyway';

  @override
  String get settingsReminders => 'Reminders';

  @override
  String get remindersHint => 'Up to 3 daily reminders on this phone.';

  @override
  String get remindersEmpty => 'No reminders set.';

  @override
  String get remindersAdd => 'Add reminder';

  @override
  String get remindersRemove => 'Remove reminder';

  @override
  String get remindersLimit => 'Maximum 3 reminders.';

  @override
  String get remindersDuplicate => 'A reminder already exists at this time.';

  @override
  String get remindersNotSaved => 'The reminder could not be saved.';

  @override
  String get remindersPermissionMissing =>
      'Notifications are off. Reminders will not show until you allow them.';

  @override
  String get remindersOpenSettings => 'Open notification settings';

  @override
  String get remindersNotificationTitle => 'Lean Tracker';

  @override
  String get remindersNotificationBody => 'Log your meals';

  @override
  String get errorNotYourAccount => 'This is not your account.';

  @override
  String get errorReauthTimedOut => 'Sign-in did not finish. Try again.';

  @override
  String get signInNoticeAccountDeleted =>
      'This account was deleted. Sign in with another account or create a new one.';

  @override
  String get settingsDeleteAccount => 'Delete account';

  @override
  String get accountDeleteTitle => 'Delete account?';

  @override
  String get accountDeleteWarning =>
      'This permanently deletes your account and all your data, including the products you added. It cannot be undone.';

  @override
  String get accountDeleteReauthHint => 'To confirm, prove it is you.';

  @override
  String get accountDeleteConfirm => 'Delete account';

  @override
  String get accountPasswordLabel => 'Password';

  @override
  String get accountContinueGoogle => 'Continue with Google';

  @override
  String get accountContinueApple => 'Continue with Apple';

  @override
  String get accountDeleteWrongPassword => 'Wrong password.';

  @override
  String get accountDeleteCancelled =>
      'Confirmation was cancelled. Nothing was deleted.';

  @override
  String get accountDeleteOffline =>
      'No connection. Your account was not deleted.';

  @override
  String get accountDeleteFailed =>
      'The account could not be deleted. Try again.';
}
