import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pl'),
  ];

  /// App name in the title bar and task switcher.
  ///
  /// In en, this message translates to:
  /// **'Lean Tracker'**
  String get appTitle;

  /// Tagline under the logo on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Log meals fast and calmly.'**
  String get loginTagline;

  /// Label of the email field.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// Label of the password field; 8 is Limits.passwordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Password (min. 8 characters)'**
  String get passwordLabel;

  /// Link on the login screen that opens the reset flow.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get forgotPasswordLink;

  /// Primary button on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// Link on the login screen that opens the sign-up screen.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUpButton;

  /// Text before the sign-up link on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccountPrompt;

  /// Title of the sign-up screen.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUpTitle;

  /// Label of the second password field on the sign-up screen.
  ///
  /// In en, this message translates to:
  /// **'Repeat password'**
  String get repeatPasswordLabel;

  /// Primary button on the sign-up screen.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountButton;

  /// Shown under the repeated password when it differs from the password.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get errorPasswordsDoNotMatch;

  /// Divider between email sign-in and social sign-in.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get orDivider;

  /// Google sign-in button.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// Apple sign-in button.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get continueWithApple;

  /// Shown under the email field for a malformed address (PRD UF-001).
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get errorInvalidEmail;

  /// Shown when the password has fewer than 8 characters (FR-001).
  ///
  /// In en, this message translates to:
  /// **'Password must have at least 8 characters.'**
  String get errorPasswordTooShort;

  /// Shown when sign-up finds an existing account (PRD UF-001).
  ///
  /// In en, this message translates to:
  /// **'This email is already registered.'**
  String get errorEmailTaken;

  /// Shown when the network is unreachable (PRD UF-001).
  ///
  /// In en, this message translates to:
  /// **'No connection. Try again.'**
  String get errorNoConnection;

  /// Shown when Google or Apple sign-in fails or is cancelled (PRD §15).
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed. Try again.'**
  String get errorSocialSignIn;

  /// Shown when sign-in credentials are rejected.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get errorWrongCredentials;

  /// Shown when the account email is not confirmed yet.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email first. Check your inbox.'**
  String get errorEmailNotConfirmed;

  /// Fallback for an unexpected failure.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorUnknown;

  /// Title of the check-email screen shown after sign-up.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkEmailTitle;

  /// Body of the check-email screen.
  ///
  /// In en, this message translates to:
  /// **'Check your email to confirm your account. Open the link on this phone.'**
  String get checkEmailBody;

  /// Button that returns to the login screen.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backToSignIn;

  /// Title of the forgot-password screen.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetTitle;

  /// Explanation on the forgot-password screen.
  ///
  /// In en, this message translates to:
  /// **'Enter your email. We will send a link to set a new password.'**
  String get resetBody;

  /// Button that requests the reset email.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get resetSend;

  /// Confirmation after the reset email was requested.
  ///
  /// In en, this message translates to:
  /// **'Check your email to reset your password.'**
  String get resetSent;

  /// Title of the new-password screen opened from the reset link.
  ///
  /// In en, this message translates to:
  /// **'Set a new password'**
  String get newPasswordTitle;

  /// Button that stores the new password.
  ///
  /// In en, this message translates to:
  /// **'Save password'**
  String get newPasswordSave;

  /// Title of the goals screen.
  ///
  /// In en, this message translates to:
  /// **'Your daily goals'**
  String get goalsTitle;

  /// Subtitle of the onboarding goals screen.
  ///
  /// In en, this message translates to:
  /// **'Enter them manually. You can change them later in settings.'**
  String get goalsSubtitle;

  /// Mascot line on the onboarding goals screen.
  ///
  /// In en, this message translates to:
  /// **'I\'m Blueberry. Let\'s start with your goals.'**
  String get goalsMascot;

  /// Label of the energy goal field; the range is Limits.goalKcalMin..goalKcalMax.
  ///
  /// In en, this message translates to:
  /// **'Energy (500–10000)'**
  String get goalKcalLabel;

  /// Label of the protein goal field.
  ///
  /// In en, this message translates to:
  /// **'Protein (0–1000)'**
  String get goalProteinLabel;

  /// Label of the fat goal field.
  ///
  /// In en, this message translates to:
  /// **'Fat (0–1000)'**
  String get goalFatLabel;

  /// Label of the carbohydrates goal field.
  ///
  /// In en, this message translates to:
  /// **'Carbohydrates (0–1000)'**
  String get goalCarbsLabel;

  /// Hint above the macro goal fields: they are suggested from the kcal goal and can be edited.
  ///
  /// In en, this message translates to:
  /// **'Protein, fat and carbohydrates fill in from your kcal (20% / 30% / 50% of the energy). Change any of them.'**
  String get goalMacrosHint;

  /// Unit suffix of the energy field.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get unitKcal;

  /// Unit suffix of the macro fields.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get unitGram;

  /// Button on the onboarding goals screen.
  ///
  /// In en, this message translates to:
  /// **'Save and go to diary'**
  String get goalsSaveAndContinue;

  /// Button on the edit goals screen.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get goalsSave;

  /// Shown when the energy goal is out of range (FR-002).
  ///
  /// In en, this message translates to:
  /// **'Enter a value from 500 to 10000.'**
  String get errorKcalRange;

  /// Shown when a macro goal is out of range.
  ///
  /// In en, this message translates to:
  /// **'Enter a value from 0 to 1000.'**
  String get errorMacroRange;

  /// Title of the settings screen.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings section for the daily goals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get settingsGoals;

  /// Energy row label in the goals summary.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get settingsEnergy;

  /// Macros row label in the goals summary.
  ///
  /// In en, this message translates to:
  /// **'Protein / fat / carbs'**
  String get settingsMacros;

  /// Settings row about language and theme.
  ///
  /// In en, this message translates to:
  /// **'Language and theme'**
  String get settingsLanguageTheme;

  /// Value of the language and theme row (FR-017).
  ///
  /// In en, this message translates to:
  /// **'Follows system settings.'**
  String get settingsFollowsSystem;

  /// Button that signs the user out.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// Bottom bar destination.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get navDiary;

  /// Bottom bar destination.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Retry button.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// Screen reader name of the mascot illustration.
  ///
  /// In en, this message translates to:
  /// **'Blueberry, the app mascot.'**
  String get mascotLabel;

  /// Screen reader label of the edit button in the Goals section of Settings.
  ///
  /// In en, this message translates to:
  /// **'Edit goals'**
  String get settingsEditGoals;

  /// Label under the remaining kcal on the Diary summary card.
  ///
  /// In en, this message translates to:
  /// **'kcal left'**
  String get diaryKcalLeft;

  /// Label of the consumed kcal on the Diary summary card.
  ///
  /// In en, this message translates to:
  /// **'Eaten'**
  String get diaryEaten;

  /// Consumed kcal compared to the goal; {goal} is the formatted kcal goal.
  ///
  /// In en, this message translates to:
  /// **'of {goal} kcal'**
  String diaryOfGoal(String goal);

  /// Protein label.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get macroProtein;

  /// Fat label.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get macroFat;

  /// Carbohydrates label.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get macroCarbs;

  /// Consumed grams of a macro over its goal, both formatted.
  ///
  /// In en, this message translates to:
  /// **'{value} / {goal} g'**
  String macroOfGoal(String value, String goal);

  /// Meal name (BR-005).
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get mealBreakfast;

  /// Meal name (BR-005).
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get mealLunch;

  /// Meal name (BR-005).
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get mealDinner;

  /// Title of the screen where the user manages the list of meals (BR-005).
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get mealsTitle;

  /// Settings section and row that opens the list of meals.
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get settingsMeals;

  /// Button and dialog title that add a custom meal.
  ///
  /// In en, this message translates to:
  /// **'Add meal'**
  String get mealsAdd;

  /// Button tooltip and dialog title that rename a meal.
  ///
  /// In en, this message translates to:
  /// **'Rename meal'**
  String get mealsRename;

  /// Button tooltip that deletes a meal.
  ///
  /// In en, this message translates to:
  /// **'Delete meal'**
  String get mealsDelete;

  /// Screen reader label of the drag handle of a meal.
  ///
  /// In en, this message translates to:
  /// **'Drag to change the order'**
  String get mealsReorder;

  /// Label of the meal name field.
  ///
  /// In en, this message translates to:
  /// **'Meal name'**
  String get mealNameLabel;

  /// Error of a meal name that is empty or too long.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of 1 to 40 characters.'**
  String get mealNameError;

  /// Shown when the list already has the most meals.
  ///
  /// In en, this message translates to:
  /// **'You can have up to 10 meals.'**
  String get mealsLimit;

  /// Shown when a change to the list of meals could not be stored.
  ///
  /// In en, this message translates to:
  /// **'Could not save the meals.'**
  String get mealsNotSaved;

  /// Shown when deleting a meal needs the whole history on the phone and it could not be fetched (no network).
  ///
  /// In en, this message translates to:
  /// **'Could not load your whole history, so the meal was not deleted. Check your connection and try again.'**
  String get mealsHistoryUnavailable;

  /// Shown in a progress dialog while a meal is deleted and the whole history is fetched first.
  ///
  /// In en, this message translates to:
  /// **'Loading your history…'**
  String get mealsFetchingHistory;

  /// Title of the dialog that deletes a meal; {meal} is its name.
  ///
  /// In en, this message translates to:
  /// **'Delete {meal}?'**
  String mealDeleteTitle(String meal);

  /// Above the choice of the meal that takes the entries of a deleted meal.
  ///
  /// In en, this message translates to:
  /// **'Its entries move to:'**
  String get mealDeleteMoveTo;

  /// Name of a default meal (BR-005).
  ///
  /// In en, this message translates to:
  /// **'Second breakfast'**
  String get mealSecondBreakfast;

  /// Name of a default meal (BR-005).
  ///
  /// In en, this message translates to:
  /// **'Afternoon snack'**
  String get mealSnack;

  /// Meal card summary: formatted kcal and the number of entries.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal · {count, plural, one{1 entry} other{{count} entries}}'**
  String mealSummary(String kcal, int count);

  /// Shown for a meal without entries (PRD UF-002).
  ///
  /// In en, this message translates to:
  /// **'No entries'**
  String get noEntries;

  /// Label under the kcal total on Meal details.
  ///
  /// In en, this message translates to:
  /// **'kcal in this meal'**
  String get mealKcalLabel;

  /// Entry line: formatted quantity with unit, then protein, fat and carbs in grams.
  ///
  /// In en, this message translates to:
  /// **'{quantity} · P {protein} · F {fat} · C {carbs}'**
  String entryLine(String quantity, String protein, String fat, String carbs);

  /// Button on Meal details that opens Add entry.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get addProduct;

  /// Header of the Add entry screen; {meal} is the meal name.
  ///
  /// In en, this message translates to:
  /// **'Add to: {meal}'**
  String addTo(String meal);

  /// Energy per 100 g or ml of a product.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal / 100 {unit}'**
  String per100(String kcal, String unit);

  /// Serving size of a product.
  ///
  /// In en, this message translates to:
  /// **'serving {size} {unit}'**
  String servingInfo(String size, String unit);

  /// Serving unit chip with its size.
  ///
  /// In en, this message translates to:
  /// **'serving ({size} {unit})'**
  String unitServingWithSize(String size, String unit);

  /// Unit: milliliter.
  ///
  /// In en, this message translates to:
  /// **'ml'**
  String get unitMl;

  /// Title of the quantity form.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityTitle;

  /// Label of the quantity field.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityLabel;

  /// Label of the meal chips on the quantity form.
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get mealLabel;

  /// Label of the date field on the quantity form.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// Save button of the quantity form.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Shown under the quantity field when it is invalid (PRD UF-003, BR-003).
  ///
  /// In en, this message translates to:
  /// **'Enter a quantity from 0.1 to 10000.'**
  String get errorQuantityRange;

  /// SnackBar when an entry could not be stored (PRD UF-002).
  ///
  /// In en, this message translates to:
  /// **'Could not save entry.'**
  String get errorEntryNotSaved;

  /// Button that deletes an entry.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get deleteEntry;

  /// Question of the delete confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete this entry?'**
  String get deleteEntryQuestion;

  /// Cancel button of a dialog.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Confirm button of the delete dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Screen reader label of the previous-day arrow.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get a11yPreviousDay;

  /// Screen reader label of the next-day arrow.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get a11yNextDay;

  /// Screen reader label of the calendar button.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get a11yPickDate;

  /// Screen reader label of a meal's plus button.
  ///
  /// In en, this message translates to:
  /// **'Add entry to {meal}'**
  String a11yAddToMeal(String meal);

  /// Screen reader label of the minus button.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity'**
  String get a11yDecrease;

  /// Screen reader label of the plus button.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity'**
  String get a11yIncrease;

  /// Spoken in place of the minus sign before a negative number.
  ///
  /// In en, this message translates to:
  /// **'minus'**
  String get a11yNegative;

  /// Label of the product search field.
  ///
  /// In en, this message translates to:
  /// **'Search products'**
  String get productsSearchLabel;

  /// Button that opens the barcode scanner.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get productsScan;

  /// Shown when a name search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No products found'**
  String get productsNoResults;

  /// The one option to add food by typing its values; the form can save it as a product.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get productsAddOwn;

  /// Note above the results when the API cannot be reached (BR-014).
  ///
  /// In en, this message translates to:
  /// **'No connection: showing only products stored on this device.'**
  String get productsOfflineResults;

  /// Note above the results when the API answered but could not ask Open Food Facts (AD13).
  ///
  /// In en, this message translates to:
  /// **'Results from Open Food Facts are temporarily unavailable.'**
  String get productsOffUnavailable;

  /// Screen-reader label of the progress bar while the API has not answered the name search yet; the device's products are already listed.
  ///
  /// In en, this message translates to:
  /// **'Searching online…'**
  String get productsSearchingOnline;

  /// Tag on the user's own product in a list.
  ///
  /// In en, this message translates to:
  /// **'Your product'**
  String get productsMine;

  /// Tag on a product another user shared.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get productsShared;

  /// Screen reader label of the edit button on an own product.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get productsEditProduct;

  /// Title of the scan screen.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scanTitle;

  /// Shown when the camera permission is denied (BP-001).
  ///
  /// In en, this message translates to:
  /// **'Camera access is off. Allow it in the system settings to scan barcodes.'**
  String get scanPermissionDenied;

  /// Link to the system settings of the app.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get scanOpenSettings;

  /// Shown when the camera cannot start.
  ///
  /// In en, this message translates to:
  /// **'The camera is not available.'**
  String get scanCameraUnavailable;

  /// Shown while a scanned barcode is looked up.
  ///
  /// In en, this message translates to:
  /// **'Looking up the product…'**
  String get scanLookingUp;

  /// OFFLINE_LOOKUP_UNAVAILABLE message (FR-005, BR-014).
  ///
  /// In en, this message translates to:
  /// **'No connection, and this product is not stored on this device.'**
  String get scanOfflineUnavailable;

  /// Shown when a scanned barcode is unknown (BR-008).
  ///
  /// In en, this message translates to:
  /// **'No product has the barcode {barcode}.'**
  String scanNotFound(String barcode);

  /// Title above several products with the same barcode.
  ///
  /// In en, this message translates to:
  /// **'Pick the product'**
  String get scanPickTitle;

  /// Option to go back to the name search.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get scanSearchByName;

  /// Title of the own-product form for a new product.
  ///
  /// In en, this message translates to:
  /// **'New product'**
  String get productFormNewTitle;

  /// Title of the form that changes the values of a diary entry typed in without a product.
  ///
  /// In en, this message translates to:
  /// **'Edit values'**
  String get productFormValuesTitle;

  /// Button on an entry typed in without a product: opens the form with its kcal and macros.
  ///
  /// In en, this message translates to:
  /// **'Edit values'**
  String get productEditValues;

  /// Title of the own-product form for an existing product.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get productFormEditTitle;

  /// Label of the product name field.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get productNameLabel;

  /// Label of the name field when the values are logged once and not saved as a product.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get productNameOptionalLabel;

  /// Label of the product brand field.
  ///
  /// In en, this message translates to:
  /// **'Brand (optional)'**
  String get productBrandLabel;

  /// Label of the product barcode field.
  ///
  /// In en, this message translates to:
  /// **'Barcode (optional)'**
  String get productBarcodeLabel;

  /// Label of the product energy field.
  ///
  /// In en, this message translates to:
  /// **'Energy per 100 (kcal)'**
  String get productKcalLabel;

  /// Label of the product protein field.
  ///
  /// In en, this message translates to:
  /// **'Protein per 100 (g)'**
  String get productProteinLabel;

  /// Label of the product fat field.
  ///
  /// In en, this message translates to:
  /// **'Fat per 100 (g)'**
  String get productFatLabel;

  /// Label of the product carbohydrates field.
  ///
  /// In en, this message translates to:
  /// **'Carbohydrates per 100 (g)'**
  String get productCarbsLabel;

  /// Choice: values are stated per 100 grams.
  ///
  /// In en, this message translates to:
  /// **'per 100 g'**
  String get productPer100g;

  /// Choice: values are stated per 100 milliliters.
  ///
  /// In en, this message translates to:
  /// **'per 100 ml'**
  String get productPer100ml;

  /// Switch that makes an own product visible to others (BR-009).
  ///
  /// In en, this message translates to:
  /// **'Share with other users'**
  String get productShare;

  /// Hint under the share switch.
  ///
  /// In en, this message translates to:
  /// **'Others can find it by name or barcode. You can turn this off any time.'**
  String get productShareHint;

  /// Checkbox of the add-product form: keep the values as a product that can be found and logged again.
  ///
  /// In en, this message translates to:
  /// **'Save as a product'**
  String get productSaveAsProduct;

  /// Hint under the save-as-product checkbox.
  ///
  /// In en, this message translates to:
  /// **'Needs a name. Leave it off to log the values once, with or without a name.'**
  String get productSaveAsProductHint;

  /// Name of a diary entry that was logged without a name and without saving a product.
  ///
  /// In en, this message translates to:
  /// **'Unnamed'**
  String get productUnnamed;

  /// Button of the product form that reads the barcode with the camera when the product has none.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode with the camera'**
  String get productScanBarcode;

  /// Tooltip of the button that replaces the barcode of the product form with a new scan.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get productRescanBarcode;

  /// Tooltip of the button that clears the barcode of the product form.
  ///
  /// In en, this message translates to:
  /// **'Remove barcode'**
  String get productRemoveBarcode;

  /// Screen reader label of the barcode shown in the product form; {code} is its digits.
  ///
  /// In en, this message translates to:
  /// **'Barcode {code}'**
  String productBarcodeSemantics(String code);

  /// Save button of the own-product form.
  ///
  /// In en, this message translates to:
  /// **'Save product'**
  String get productSave;

  /// Button of the form that logs values without saving a product.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get productContinue;

  /// Delete button of the own-product form.
  ///
  /// In en, this message translates to:
  /// **'Delete product'**
  String get productDelete;

  /// Question of the delete-product dialog (FR-008, BR-007).
  ///
  /// In en, this message translates to:
  /// **'Delete this product? Entries you already logged stay as they are.'**
  String get productDeleteQuestion;

  /// Shown when an own product cannot be stored.
  ///
  /// In en, this message translates to:
  /// **'Could not save the product.'**
  String get productNotSaved;

  /// Error under the product name field.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of 1 to 120 characters.'**
  String get productErrorName;

  /// Error under the product brand field.
  ///
  /// In en, this message translates to:
  /// **'The brand can have up to 80 characters.'**
  String get productErrorBrand;

  /// Error under the product barcode field.
  ///
  /// In en, this message translates to:
  /// **'Enter 8 to 13 digits.'**
  String get productErrorBarcode;

  /// Error under the barcode field when it is already used (D-68).
  ///
  /// In en, this message translates to:
  /// **'You already have a product with this barcode.'**
  String get productErrorDuplicateBarcode;

  /// Error under the product energy field.
  ///
  /// In en, this message translates to:
  /// **'Enter kcal from 0 to 9999.'**
  String get productErrorKcal;

  /// Error under a product protein, fat or carbohydrates field.
  ///
  /// In en, this message translates to:
  /// **'Enter a value from 0 to 100.'**
  String get productErrorMacro;

  /// Error under the product serving size field.
  ///
  /// In en, this message translates to:
  /// **'Enter a size from 0.1 to 10000.'**
  String get productErrorServing;

  /// Title of the information screen.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// Attribution required by the ODbL for Open Food Facts data.
  ///
  /// In en, this message translates to:
  /// **'Food data comes from Open Food Facts (openfoodfacts.org), made available under the Open Database License (ODbL). Individual contents are under the Database Contents License.'**
  String get aboutOffAttribution;

  /// Settings row that opens the information screen.
  ///
  /// In en, this message translates to:
  /// **'About and data sources'**
  String get settingsAbout;

  /// Button on Meal details that opens the copy screen (PRD BP-004).
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyMeal;

  /// Title of the copy-meal screen (PRD BP-004).
  ///
  /// In en, this message translates to:
  /// **'Copy meal'**
  String get copyMealTitle;

  /// Names the source meal and day on the copy-meal screen.
  ///
  /// In en, this message translates to:
  /// **'From: {meal}, {date}'**
  String copySource(String meal, String date);

  /// Label of the target meal choice on the copy-meal screen.
  ///
  /// In en, this message translates to:
  /// **'To meal'**
  String get copyTargetMealLabel;

  /// Label of the target date button on the copy-meal screen.
  ///
  /// In en, this message translates to:
  /// **'To date'**
  String get copyTargetDateLabel;

  /// Button that starts copying; {count} is the number of entries in the source meal.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copy 1 entry} other{Copy {count} entries}}'**
  String copyEntriesButton(int count);

  /// Title of the confirmation dialog before a meal is copied.
  ///
  /// In en, this message translates to:
  /// **'Copy to {meal}?'**
  String copyConfirmTitle(String meal);

  /// Body of the copy confirmation: how many entries and kcal, and where they go.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry} other{{count} entries}} ({kcal} kcal) will be added to {meal} on {date}. Existing entries stay.'**
  String copyConfirmBody(int count, String kcal, String meal, String date);

  /// Shown when copying a meal failed to save.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy the meal. Nothing was changed.'**
  String get errorCopyNotSaved;

  /// Shown when the source meal turned out to be empty.
  ///
  /// In en, this message translates to:
  /// **'This meal has no entries to copy.'**
  String get errorCopyEmpty;

  /// Tab of Add entry: name search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get tabSearch;

  /// Tab of Add entry: favorite products (PRD FR-009).
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get tabFavorites;

  /// Tab of Add entry: recently used products (PRD FR-009).
  ///
  /// In en, this message translates to:
  /// **'Recents'**
  String get tabRecents;

  /// Empty state of the Favorites tab.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get favoritesEmpty;

  /// Empty state of the Recents tab.
  ///
  /// In en, this message translates to:
  /// **'No recent products'**
  String get recentsEmpty;

  /// Screen reader label of the star on a product that is not a favorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get favoriteAdd;

  /// Screen reader label of the star on a favorite product.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get favoriteRemove;

  /// Shown when the star could not be saved.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update favorites.'**
  String get errorFavoriteNotSaved;

  /// Bottom bar destination: the weekly summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get navSummary;

  /// Title of the weekly summary screen.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get summaryTitle;

  /// Label of the dashed goal line of the weekly chart.
  ///
  /// In en, this message translates to:
  /// **'Goal {kcal} kcal'**
  String summaryGoalLine(String kcal);

  /// Label of the average daily kcal; days without entries are not counted (PRD BR-015).
  ///
  /// In en, this message translates to:
  /// **'Average (days with entries)'**
  String get summaryAverageLabel;

  /// Shown instead of an average when no day of the week has entries (PRD UF-005).
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get summaryNoAverage;

  /// Legend under the weekly chart: bars over the kcal goal have another color.
  ///
  /// In en, this message translates to:
  /// **'Brown bars are above the goal'**
  String get summaryOverGoalNote;

  /// Heading of the macro averages under the weekly chart.
  ///
  /// In en, this message translates to:
  /// **'Average macros per day'**
  String get summaryMacrosTitle;

  /// Average grams of a macro against its daily goal.
  ///
  /// In en, this message translates to:
  /// **'{value} / {goal} g'**
  String summaryMacroAverage(String value, String goal);

  /// Screen reader text for one bar of the weekly chart.
  ///
  /// In en, this message translates to:
  /// **'{day}: {kcal} kcal'**
  String summaryChartDay(String day, String kcal);

  /// Screen reader summary of the weekly chart; {days} lists the bars.
  ///
  /// In en, this message translates to:
  /// **'Calories per day, last 7 days. Goal {goal} kcal. {days}'**
  String summaryChartLabel(String goal, String days);

  /// Shown instead of the entries and totals of a day that is not on the device and cannot be fetched (sync).
  ///
  /// In en, this message translates to:
  /// **'No connection — this day is not on the device yet'**
  String get diaryDayOffline;

  /// Shown instead of the weekly chart when some of the 7 days are not on the device and cannot be fetched (sync).
  ///
  /// In en, this message translates to:
  /// **'No connection — this week is not on the device yet'**
  String get summaryWeekOffline;

  /// Title of the sync section in Settings.
  ///
  /// In en, this message translates to:
  /// **'Synchronization'**
  String get syncTitle;

  /// When the last sync finished; {time} is a date and time.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {time}'**
  String syncLastSync(String time);

  /// Shown in Settings before the first sync has finished.
  ///
  /// In en, this message translates to:
  /// **'Last sync: not yet'**
  String get syncNeverSynced;

  /// Changes the server refused and the app dropped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Could not sync {count} change} other{Could not sync {count} changes}}'**
  String syncFailedChanges(int count);

  /// Sync could not reach the server.
  ///
  /// In en, this message translates to:
  /// **'No connection. Changes are sent when it is back.'**
  String get syncProblemOffline;

  /// The server failed or answered something unexpected.
  ///
  /// In en, this message translates to:
  /// **'Sync failed. The app will try again.'**
  String get syncProblemFailed;

  /// The access token was refused.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Sign in again to sync.'**
  String get syncProblemUnauthorized;

  /// Button that runs a sync now.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// The label of the sync button while a sync runs.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncInProgress;

  /// Screen reader text of the dot on the Settings tab.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} change not sent yet} other{{count} changes not sent yet}}'**
  String syncBadgePending(int count);

  /// Screen reader text of the exclamation mark on the Settings tab.
  ///
  /// In en, this message translates to:
  /// **'Sync problem'**
  String get syncBadgeError;

  /// Title of the dialog shown when signing out with changes that were not synced.
  ///
  /// In en, this message translates to:
  /// **'Unsent changes'**
  String get signOutUnsentTitle;

  /// Body of the sign-out warning.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{You have {count} unsent change. Signing out without sync will delete it.} other{You have {count} unsent changes. Signing out without sync will delete them.}}'**
  String signOutUnsentMessage(int count);

  /// Button of the sign-out warning that signs out and deletes the unsent changes.
  ///
  /// In en, this message translates to:
  /// **'Sign out anyway'**
  String get signOutAnyway;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Up to 3 daily reminders on this phone.'**
  String get remindersHint;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'No reminders set.'**
  String get remindersEmpty;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Add reminder'**
  String get remindersAdd;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Remove reminder'**
  String get remindersRemove;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Maximum 3 reminders.'**
  String get remindersLimit;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'A reminder already exists at this time.'**
  String get remindersDuplicate;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'The reminder could not be saved.'**
  String get remindersNotSaved;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Notifications are off. Reminders will not show until you allow them.'**
  String get remindersPermissionMissing;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Open notification settings'**
  String get remindersOpenSettings;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Lean Tracker'**
  String get remindersNotificationTitle;

  /// Reminders (M7).
  ///
  /// In en, this message translates to:
  /// **'Log your meals'**
  String get remindersNotificationBody;

  /// Re-auth and account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'This is not your account.'**
  String get errorNotYourAccount;

  /// Re-auth and account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Sign-in did not finish. Try again.'**
  String get errorReauthTimedOut;

  /// Re-auth and account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'This account was deleted. Sign in with another account or create a new one.'**
  String get signInNoticeAccountDeleted;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get settingsDeleteAccount;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get accountDeleteTitle;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account and all your data, including the products you added. It cannot be undone.'**
  String get accountDeleteWarning;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'To confirm, prove it is you.'**
  String get accountDeleteReauthHint;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get accountDeleteConfirm;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPasswordLabel;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get accountContinueGoogle;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get accountContinueApple;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Wrong password.'**
  String get accountDeleteWrongPassword;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'Confirmation was cancelled. Nothing was deleted.'**
  String get accountDeleteCancelled;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'No connection. Your account was not deleted.'**
  String get accountDeleteOffline;

  /// Account deletion (M7).
  ///
  /// In en, this message translates to:
  /// **'The account could not be deleted. Try again.'**
  String get accountDeleteFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pl':
      return AppLocalizationsPl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
