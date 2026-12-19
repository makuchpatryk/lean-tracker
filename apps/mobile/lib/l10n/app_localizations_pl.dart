// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get appTitle => 'Lean Tracker';

  @override
  String get loginTagline => 'Zapisuj posiłki szybko i na spokojnie.';

  @override
  String get emailLabel => 'E-mail';

  @override
  String get passwordLabel => 'Hasło (min. 8 znaków)';

  @override
  String get forgotPasswordLink => 'Nie pamiętasz hasła?';

  @override
  String get signInButton => 'Zaloguj się';

  @override
  String get signUpButton => 'Załóż konto';

  @override
  String get noAccountPrompt => 'Nie masz konta?';

  @override
  String get signUpTitle => 'Załóż konto';

  @override
  String get repeatPasswordLabel => 'Powtórz hasło';

  @override
  String get createAccountButton => 'Załóż konto';

  @override
  String get errorPasswordsDoNotMatch => 'Hasła nie są takie same.';

  @override
  String get orDivider => 'lub';

  @override
  String get continueWithGoogle => 'Kontynuuj z Google';

  @override
  String get continueWithApple => 'Kontynuuj z Apple';

  @override
  String get errorInvalidEmail => 'Podaj poprawny adres e-mail.';

  @override
  String get errorPasswordTooShort => 'Hasło musi mieć co najmniej 8 znaków.';

  @override
  String get errorEmailTaken => 'Ten e-mail jest już zarejestrowany.';

  @override
  String get errorNoConnection => 'Brak połączenia. Spróbuj ponownie.';

  @override
  String get errorSocialSignIn =>
      'Logowanie nie powiodło się. Spróbuj ponownie.';

  @override
  String get errorWrongCredentials => 'Nieprawidłowy e-mail lub hasło.';

  @override
  String get errorEmailNotConfirmed =>
      'Najpierw potwierdź e-mail. Sprawdź skrzynkę.';

  @override
  String get errorUnknown => 'Coś poszło nie tak. Spróbuj ponownie.';

  @override
  String get checkEmailTitle => 'Sprawdź skrzynkę';

  @override
  String get checkEmailBody =>
      'Sprawdź skrzynkę e-mail, aby potwierdzić konto. Otwórz link na tym telefonie.';

  @override
  String get backToSignIn => 'Wróć do logowania';

  @override
  String get resetTitle => 'Resetuj hasło';

  @override
  String get resetBody =>
      'Podaj e-mail. Wyślemy link do ustawienia nowego hasła.';

  @override
  String get resetSend => 'Wyślij link';

  @override
  String get resetSent => 'Sprawdź skrzynkę e-mail, aby zresetować hasło.';

  @override
  String get newPasswordTitle => 'Ustaw nowe hasło';

  @override
  String get newPasswordSave => 'Zapisz hasło';

  @override
  String get goalsTitle => 'Twoje dzienne cele';

  @override
  String get goalsSubtitle =>
      'Wpisz je ręcznie. Zmienisz je później w ustawieniach.';

  @override
  String get goalsMascot => 'Jestem Borówka. Zacznijmy od Twoich celów.';

  @override
  String get goalKcalLabel => 'Energia (500–10000)';

  @override
  String get goalProteinLabel => 'Białko (0–1000)';

  @override
  String get goalFatLabel => 'Tłuszcz (0–1000)';

  @override
  String get goalCarbsLabel => 'Węglowodany (0–1000)';

  @override
  String get goalMacrosHint =>
      'Białko, tłuszcz i węglowodany uzupełniają się z kcal (20% / 30% / 50% energii). Każde możesz zmienić.';

  @override
  String get unitKcal => 'kcal';

  @override
  String get unitGram => 'g';

  @override
  String get goalsSaveAndContinue => 'Zapisz i przejdź do dziennika';

  @override
  String get goalsSave => 'Zapisz';

  @override
  String get errorKcalRange => 'Podaj wartość od 500 do 10000.';

  @override
  String get errorMacroRange => 'Podaj wartość od 0 do 1000.';

  @override
  String get settingsTitle => 'Ustawienia';

  @override
  String get settingsGoals => 'Cele';

  @override
  String get settingsEnergy => 'Energia';

  @override
  String get settingsMacros => 'Białko / tłuszcz / węgle';

  @override
  String get settingsLanguageTheme => 'Język i motyw';

  @override
  String get settingsFollowsSystem => 'Zgodnie z ustawieniami systemu.';

  @override
  String get signOut => 'Wyloguj się';

  @override
  String get navDiary => 'Dziennik';

  @override
  String get navSettings => 'Ustawienia';

  @override
  String get retry => 'Spróbuj ponownie';

  @override
  String get mascotLabel => 'Borówka, maskotka aplikacji.';

  @override
  String get settingsEditGoals => 'Edytuj cele';

  @override
  String get diaryKcalLeft => 'kcal zostało';

  @override
  String get diaryEaten => 'Zjedzone';

  @override
  String diaryOfGoal(String goal) {
    return 'z $goal kcal';
  }

  @override
  String get macroProtein => 'Białko';

  @override
  String get macroFat => 'Tłuszcz';

  @override
  String get macroCarbs => 'Węgle';

  @override
  String macroOfGoal(String value, String goal) {
    return '$value / $goal g';
  }

  @override
  String get mealBreakfast => 'Śniadanie';

  @override
  String get mealLunch => 'Obiad';

  @override
  String get mealDinner => 'Kolacja';

  @override
  String get mealsTitle => 'Posiłki';

  @override
  String get settingsMeals => 'Posiłki';

  @override
  String get mealsAdd => 'Dodaj posiłek';

  @override
  String get mealsRename => 'Zmień nazwę posiłku';

  @override
  String get mealsDelete => 'Usuń posiłek';

  @override
  String get mealsReorder => 'Przeciągnij, aby zmienić kolejność';

  @override
  String get mealNameLabel => 'Nazwa posiłku';

  @override
  String get mealNameError => 'Wpisz nazwę od 1 do 40 znaków.';

  @override
  String get mealsLimit => 'Możesz mieć najwyżej 10 posiłków.';

  @override
  String get mealsNotSaved => 'Nie udało się zapisać posiłków.';

  @override
  String get mealsHistoryUnavailable =>
      'Nie udało się pobrać całej historii, więc posiłek nie został usunięty. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get mealsFetchingHistory => 'Pobieram historię…';

  @override
  String mealDeleteTitle(String meal) {
    return 'Usunąć $meal?';
  }

  @override
  String get mealDeleteMoveTo => 'Jego wpisy trafią do:';

  @override
  String get mealSecondBreakfast => 'II śniadanie';

  @override
  String get mealSnack => 'Podwieczorek';

  @override
  String mealSummary(String kcal, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wpisu',
      many: '$count wpisów',
      few: '$count wpisy',
      one: '1 wpis',
    );
    return '$kcal kcal · $_temp0';
  }

  @override
  String get noEntries => 'Brak wpisów';

  @override
  String get mealKcalLabel => 'kcal w tym posiłku';

  @override
  String entryLine(String quantity, String protein, String fat, String carbs) {
    return '$quantity · B $protein · T $fat · W $carbs';
  }

  @override
  String get addProduct => 'Dodaj produkt';

  @override
  String addTo(String meal) {
    return 'Dodaj do: $meal';
  }

  @override
  String per100(String kcal, String unit) {
    return '$kcal kcal / 100 $unit';
  }

  @override
  String servingInfo(String size, String unit) {
    return 'porcja $size $unit';
  }

  @override
  String unitServingWithSize(String size, String unit) {
    return 'porcja ($size $unit)';
  }

  @override
  String get unitMl => 'ml';

  @override
  String get quantityTitle => 'Ilość';

  @override
  String get quantityLabel => 'Ilość';

  @override
  String get mealLabel => 'Posiłek';

  @override
  String get dateLabel => 'Data';

  @override
  String get save => 'Zapisz';

  @override
  String get errorQuantityRange => 'Podaj ilość od 0,1 do 10000.';

  @override
  String get errorEntryNotSaved => 'Nie udało się zapisać wpisu.';

  @override
  String get deleteEntry => 'Usuń wpis';

  @override
  String get deleteEntryQuestion => 'Usunąć ten wpis?';

  @override
  String get cancel => 'Anuluj';

  @override
  String get delete => 'Usuń';

  @override
  String get a11yPreviousDay => 'Poprzedni dzień';

  @override
  String get a11yNextDay => 'Następny dzień';

  @override
  String get a11yPickDate => 'Wybierz datę';

  @override
  String a11yAddToMeal(String meal) {
    return 'Dodaj wpis do: $meal';
  }

  @override
  String get a11yDecrease => 'Zmniejsz ilość';

  @override
  String get a11yIncrease => 'Zwiększ ilość';

  @override
  String get a11yNegative => 'minus';

  @override
  String get productsSearchLabel => 'Szukaj produktów';

  @override
  String get productsScan => 'Skanuj kod kreskowy';

  @override
  String get productsNoResults => 'Nie znaleziono produktów';

  @override
  String get productsAddOwn => 'Dodaj produkt';

  @override
  String get productsOfflineResults =>
      'Brak połączenia: widać tylko produkty zapisane na tym telefonie.';

  @override
  String get productsOffUnavailable =>
      'Wyniki z Open Food Facts są chwilowo niedostępne.';

  @override
  String get productsSearchingOnline => 'Szukam online…';

  @override
  String get productsMine => 'Twój produkt';

  @override
  String get productsShared => 'Udostępniony';

  @override
  String get productsEditProduct => 'Edytuj produkt';

  @override
  String get scanTitle => 'Skanuj kod kreskowy';

  @override
  String get scanPermissionDenied =>
      'Dostęp do aparatu jest wyłączony. Włącz go w ustawieniach systemu, aby skanować kody.';

  @override
  String get scanOpenSettings => 'Otwórz ustawienia';

  @override
  String get scanCameraUnavailable => 'Aparat jest niedostępny.';

  @override
  String get scanLookingUp => 'Szukam produktu…';

  @override
  String get scanOfflineUnavailable =>
      'Brak połączenia, a tego produktu nie ma na tym telefonie.';

  @override
  String scanNotFound(String barcode) {
    return 'Żaden produkt nie ma kodu $barcode.';
  }

  @override
  String get scanPickTitle => 'Wybierz produkt';

  @override
  String get scanSearchByName => 'Szukaj po nazwie';

  @override
  String get productFormNewTitle => 'Nowy produkt';

  @override
  String get productFormValuesTitle => 'Edytuj wartości';

  @override
  String get productEditValues => 'Edytuj wartości';

  @override
  String get productFormEditTitle => 'Edytuj produkt';

  @override
  String get productNameLabel => 'Nazwa';

  @override
  String get productNameOptionalLabel => 'Nazwa (opcjonalnie)';

  @override
  String get productBrandLabel => 'Marka (opcjonalnie)';

  @override
  String get productBarcodeLabel => 'Kod kreskowy (opcjonalnie)';

  @override
  String get productKcalLabel => 'Energia na 100 (kcal)';

  @override
  String get productProteinLabel => 'Białko na 100 (g)';

  @override
  String get productFatLabel => 'Tłuszcz na 100 (g)';

  @override
  String get productCarbsLabel => 'Węglowodany na 100 (g)';

  @override
  String get productPer100g => 'na 100 g';

  @override
  String get productPer100ml => 'na 100 ml';

  @override
  String get productShare => 'Udostępnij innym użytkownikom';

  @override
  String get productShareHint =>
      'Inni znajdą go po nazwie lub kodzie. Możesz to wyłączyć w każdej chwili.';

  @override
  String get productSaveAsProduct => 'Zapisz jako produkt';

  @override
  String get productSaveAsProductHint =>
      'Wymaga nazwy. Wyłącz, aby dodać wartości jednorazowo, z nazwą lub bez.';

  @override
  String get productUnnamed => 'Bez nazwy';

  @override
  String get productScanBarcode => 'Skanuj kod aparatem';

  @override
  String get productRescanBarcode => 'Skanuj ponownie';

  @override
  String get productRemoveBarcode => 'Usuń kod';

  @override
  String productBarcodeSemantics(String code) {
    return 'Kod kreskowy $code';
  }

  @override
  String get productSave => 'Zapisz produkt';

  @override
  String get productContinue => 'Dalej';

  @override
  String get productDelete => 'Usuń produkt';

  @override
  String get productDeleteQuestion =>
      'Usunąć ten produkt? Wpisy, które już dodałeś, zostaną bez zmian.';

  @override
  String get productNotSaved => 'Nie udało się zapisać produktu.';

  @override
  String get productErrorName => 'Wpisz nazwę od 1 do 120 znaków.';

  @override
  String get productErrorBrand => 'Marka może mieć do 80 znaków.';

  @override
  String get productErrorBarcode => 'Wpisz od 8 do 13 cyfr.';

  @override
  String get productErrorDuplicateBarcode => 'Masz już produkt z tym kodem.';

  @override
  String get productErrorKcal => 'Wpisz kcal od 0 do 9999.';

  @override
  String get productErrorMacro => 'Wpisz wartość od 0 do 100.';

  @override
  String get productErrorServing => 'Wpisz wielkość od 0,1 do 10000.';

  @override
  String get aboutTitle => 'O aplikacji';

  @override
  String get aboutOffAttribution =>
      'Dane o żywności pochodzą z Open Food Facts (openfoodfacts.org), udostępnione na licencji Open Database License (ODbL). Poszczególne treści podlegają licencji Database Contents License.';

  @override
  String get settingsAbout => 'O aplikacji i źródła danych';

  @override
  String get copyMeal => 'Kopiuj';

  @override
  String get copyMealTitle => 'Kopiuj posiłek';

  @override
  String copySource(String meal, String date) {
    return 'Z: $meal, $date';
  }

  @override
  String get copyTargetMealLabel => 'Do posiłku';

  @override
  String get copyTargetDateLabel => 'Na dzień';

  @override
  String copyEntriesButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kopiuj $count wpisu',
      many: 'Kopiuj $count wpisów',
      few: 'Kopiuj $count wpisy',
      one: 'Kopiuj 1 wpis',
    );
    return '$_temp0';
  }

  @override
  String copyConfirmTitle(String meal) {
    return 'Skopiować do: $meal?';
  }

  @override
  String copyConfirmBody(int count, String kcal, String meal, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wpisu',
      many: '$count wpisów',
      few: '$count wpisy',
      one: '1 wpis',
    );
    return '$_temp0 ($kcal kcal) zostanie dodane do: $meal, $date. Istniejące wpisy zostają.';
  }

  @override
  String get errorCopyNotSaved =>
      'Nie udało się skopiować posiłku. Nic nie zostało zmienione.';

  @override
  String get errorCopyEmpty => 'Ten posiłek nie ma wpisów do skopiowania.';

  @override
  String get tabSearch => 'Szukaj';

  @override
  String get tabFavorites => 'Ulubione';

  @override
  String get tabRecents => 'Ostatnie';

  @override
  String get favoritesEmpty => 'Brak ulubionych';

  @override
  String get recentsEmpty => 'Brak ostatnich produktów';

  @override
  String get favoriteAdd => 'Dodaj do ulubionych';

  @override
  String get favoriteRemove => 'Usuń z ulubionych';

  @override
  String get errorFavoriteNotSaved => 'Nie udało się zaktualizować ulubionych.';

  @override
  String get navSummary => 'Podsumowanie';

  @override
  String get summaryTitle => 'Ostatnie 7 dni';

  @override
  String summaryGoalLine(String kcal) {
    return 'Cel $kcal kcal';
  }

  @override
  String get summaryAverageLabel => 'Średnia (dni z wpisami)';

  @override
  String get summaryNoAverage => '—';

  @override
  String get summaryOverGoalNote => 'Brązowe słupki przekraczają cel';

  @override
  String get summaryMacrosTitle => 'Średnie makro dziennie';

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
    return 'Kalorie dziennie, ostatnie 7 dni. Cel $goal kcal. $days';
  }

  @override
  String get diaryDayOffline =>
      'Brak połączenia — ten dzień nie jest jeszcze na urządzeniu';

  @override
  String get summaryWeekOffline =>
      'Brak połączenia — ten tydzień nie jest jeszcze na urządzeniu';

  @override
  String get syncTitle => 'Synchronizacja';

  @override
  String syncLastSync(String time) {
    return 'Ostatnia synchronizacja: $time';
  }

  @override
  String get syncNeverSynced => 'Ostatnia synchronizacja: jeszcze nie było';

  @override
  String syncFailedChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nie udało się zsynchronizować $count zmian',
      many: 'Nie udało się zsynchronizować $count zmian',
      few: 'Nie udało się zsynchronizować $count zmian',
      one: 'Nie udało się zsynchronizować $count zmiany',
    );
    return '$_temp0';
  }

  @override
  String get syncProblemOffline =>
      'Brak połączenia. Zmiany zostaną wysłane, gdy wróci.';

  @override
  String get syncProblemFailed =>
      'Synchronizacja nie powiodła się. Aplikacja spróbuje ponownie.';

  @override
  String get syncProblemUnauthorized =>
      'Sesja wygasła. Zaloguj się ponownie, aby synchronizować.';

  @override
  String get syncNow => 'Synchronizuj teraz';

  @override
  String get syncInProgress => 'Synchronizuję…';

  @override
  String syncBadgePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zmiany jeszcze niewysłanej',
      many: '$count zmian jeszcze niewysłanych',
      few: '$count zmiany jeszcze niewysłane',
      one: '$count zmiana jeszcze niewysłana',
    );
    return '$_temp0';
  }

  @override
  String get syncBadgeError => 'Problem z synchronizacją';

  @override
  String get signOutUnsentTitle => 'Niewysłane zmiany';

  @override
  String signOutUnsentMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Masz $count niewysłanej zmiany. Wylogowanie bez sync je usunie.',
      many: 'Masz $count niewysłanych zmian. Wylogowanie bez sync je usunie.',
      few: 'Masz $count niewysłane zmiany. Wylogowanie bez sync je usunie.',
      one: 'Masz $count niewysłaną zmianę. Wylogowanie bez sync ją usunie.',
    );
    return '$_temp0';
  }

  @override
  String get signOutAnyway => 'Wyloguj mimo to';

  @override
  String get settingsReminders => 'Przypomnienia';

  @override
  String get remindersHint => 'Do 3 dziennych przypomnień na tym telefonie.';

  @override
  String get remindersEmpty => 'Brak przypomnień.';

  @override
  String get remindersAdd => 'Dodaj przypomnienie';

  @override
  String get remindersRemove => 'Usuń przypomnienie';

  @override
  String get remindersLimit => 'Maksymalnie 3 przypomnienia.';

  @override
  String get remindersDuplicate => 'Przypomnienie o tej godzinie już istnieje.';

  @override
  String get remindersNotSaved => 'Nie udało się zapisać przypomnienia.';

  @override
  String get remindersPermissionMissing =>
      'Powiadomienia są wyłączone. Przypomnienia nie będą się pokazywać, dopóki ich nie włączysz.';

  @override
  String get remindersOpenSettings => 'Otwórz ustawienia powiadomień';

  @override
  String get remindersNotificationTitle => 'Lean Tracker';

  @override
  String get remindersNotificationBody => 'Zapisz swoje posiłki';

  @override
  String get errorNotYourAccount => 'To nie jest Twoje konto.';

  @override
  String get errorReauthTimedOut =>
      'Logowanie nie zostało dokończone. Spróbuj ponownie.';

  @override
  String get signInNoticeAccountDeleted =>
      'To konto zostało usunięte. Zaloguj się na inne konto albo utwórz nowe.';

  @override
  String get settingsDeleteAccount => 'Usuń konto';

  @override
  String get accountDeleteTitle => 'Usunąć konto?';

  @override
  String get accountDeleteWarning =>
      'To trwale usunie Twoje konto i wszystkie dane, w tym dodane produkty. Nie da się tego cofnąć.';

  @override
  String get accountDeleteReauthHint => 'Aby potwierdzić, udowodnij, że to Ty.';

  @override
  String get accountDeleteConfirm => 'Usuń konto';

  @override
  String get accountPasswordLabel => 'Hasło';

  @override
  String get accountContinueGoogle => 'Kontynuuj z Google';

  @override
  String get accountContinueApple => 'Kontynuuj z Apple';

  @override
  String get accountDeleteWrongPassword => 'Złe hasło.';

  @override
  String get accountDeleteCancelled =>
      'Potwierdzenie zostało anulowane. Nic nie usunięto.';

  @override
  String get accountDeleteOffline =>
      'Brak połączenia. Konto nie zostało usunięte.';

  @override
  String get accountDeleteFailed =>
      'Nie udało się usunąć konta. Spróbuj ponownie.';
}
