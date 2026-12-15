# Kod kreskowy produktu tylko do odczytu

## Goal
W formularzu własnego produktu pole tekstowe kodu kreskowego zostaje zastąpione sekcją tylko do odczytu: narysowany kod kreskowy z cyframi, dodawany i zmieniany wyłącznie kamerą, z opcją wyczyszczenia. Bez zmian w danych, API i synchronizacji.

## Approach
- **[decision]** Własny encoder kodu w `products/domain` (czysta funkcja: cyfry -> lista modułów pasków, `null` gdy kodu nie da się narysować) + `CustomPainter` w `products/presentation`. Rejected: pakiet `barcode_widget`. (Q1)
- **[decision]** Rysowane są tylko kody z poprawną cyfrą kontrolną: 13 cyfr -> EAN-13, 12 -> UPC-A, 8 -> EAN-8. Każdy inny kod (np. 10 cyfr, UPC-E, zła suma) jest pokazany jako sam numer tekstem. Format kodu nie jest zapisywany. Rejected: obsługa UPC-E, zapisywanie formatu. (Q2, analysis.md: Edge cases)
- **[decision]** Układ: bez kodu - przycisk „Skanuj kod”; z kodem - biała karta z czarnymi paskami (także w trybie ciemnym, żeby kod dało się zeskanować) i cyframi pod spodem, obok ikony „skanuj ponownie” i „usuń”. Błąd kodu (duplikat) pod sekcją. Sekcja jest widoczna tylko gdy „Zapisz jako produkt” jest włączone, jak dziś. (Q3)
- **[fit]** „Usuń” ustawia pusty kod; `validateDraft` zamienia pusty kod na `null`, a edycja nadpisuje kod produktu, więc domena, kontrakt i sync się nie zmieniają. Skan używa istniejącego `showBarcodeScanSheet`. Bez nowej zależności, zgodnie z code-quality.md. (Q1)
- **[docs to update]** `.ai-flow/docs/prd.md`, sekcja formularza własnego produktu (krok 2): „barcode (optional; typed or read with the camera)” -> „barcode (optional; read with the camera only, shown as a barcode image, can be cleared)”. (Q2)

## Steps
1. [x] `apps/mobile/lib/products/domain/barcode_bars.dart`: `List<bool>? barcodeBars(String code)` - tabele wzorów L/G/R, parzystość pierwszej cyfry EAN-13, guardy start/środek/koniec, sprawdzenie cyfry kontrolnej; 13 -> EAN-13, 12 -> UPC-A (jako EAN-13 z wiodącym `0`), 8 -> EAN-8, w innym przypadku `null`. Docstring z odniesieniem do FR-005.
2. [x] `apps/mobile/test/products/domain/barcode_bars_test.dart`: znane poprawne kody EAN-13 (np. `5901234123457`), UPC-A i EAN-8 dają oczekiwaną liczbę modułów (95 / 95 / 67) i poprawny wzór; zła cyfra kontrolna, 10 cyfr, litery i pusty ciąg dają `null`.
3. [x] `apps/mobile/lib/products/presentation/barcode_view.dart`: widget `BarcodeView(code)` - biała karta, `CustomPainter` rysuje paski z `barcodeBars`, cyfry pod spodem; gdy `barcodeBars` zwraca `null`, sam numer tekstem. Czarne na białym niezależnie od motywu. `Semantics` z etykietą z ARB i cyframi. Skaluje się do 360 dp.
4. [x] ARB `app_pl.arb` i `app_en.arb` (potem `make gen-dart` lub generacja l10n): klucze na nagłówek sekcji kodu, „Skanuj kod”, „Skanuj ponownie”, „Usuń kod” i etykietę semantyczną obrazka; nieużywane po zmianie klucze (np. `productBarcodeLabel`) usunąć lub przepiąć.
5. [x] `apps/mobile/lib/products/presentation/product_form_screen.dart`: zamienić `TextEditingController _barcode` i pole `field(...)` na stan `String _barcode` i sekcję z kroku 3: bez kodu - przycisk „Skanuj kod”; z kodem - `BarcodeView` + `IconButton` skanuj ponownie (`_scanBarcode`) i usuń (ustawia `''`, czyści błąd `ProductField.barcode`); tekst błędu z `_error(l10n, ProductField.barcode)` pod sekcją. `_draft()` przekazuje `_barcode`. Aktualizacja docstringu klasy (koniec „typed or read”).
6. [x] `apps/mobile/test/products/presentation/product_form_screen_test.dart` (i `products_a11y_test.dart`, jeśli dotyczy): dostosować testy „a scanned barcode is filled in”, duplikatu kodu i „the camera button fills the barcode field” do nowego UI (szukać `BarcodeView` / cyfr zamiast pola tekstowego); dodać test, że „usuń” czyści kod i pokazuje przycisk „Skanuj kod”.
7. [x] `.ai-flow/docs/prd.md`: zaktualizować opis pola kodu w formularzu własnego produktu (patrz Approach, docs to update).

## Edge cases and risks
- Formularz otwarty po nieudanym skanie (BR-008, `initialBarcode`) -> od razu pokazuje narysowany kod. (Q3)
- Stary kod wpisany ręcznie, którego nie da się narysować (10 cyfr, zła suma, UPC-E) -> sam numer tekstem + „skanuj ponownie” / „usuń”; zapis działa jak dziś, bo walidacja 8-13 cyfr się nie zmienia. (Q2, analysis.md: Edge cases)
- Zeskanowany kod, który użytkownik ma już w innym produkcie -> istniejący błąd duplikatu pod sekcją kodu. (Q3)
- Tryb ciemny -> karta zawsze biała z czarnymi paskami, inaczej kod byłby nieczytelny dla skanerów. (Q3)
- **[risk]** Błąd w tabelach kodowania da kod, który wygląda poprawnie, ale się nie skanuje - testy jednostkowe na znanych kodach (krok 2) + ręczny test: zeskanować narysowany kod drugim telefonem. (Q1, Q4)

## Tests
- Unit encodera w `apps/mobile/test/products/domain/barcode_bars_test.dart` - covers step 1 (Q4)
- Testy widgetów formularza w `apps/mobile/test/products/presentation/product_form_screen_test.dart` - covers step 5 (Q4)
- Testy nie są uruchamiane w tym etapie; użytkownik testuje ręcznie na telefonie (`make phone`). (Q4)
- For the `test` stage: ręczny skan narysowanego kodu (EAN-13, UPC-A, EAN-8) innym urządzeniem; widok w trybie ciemnym i przy dużej czcionce.

## Done when
- W formularzu nie da się wpisać kodu z klawiatury; kod dodaje się i zmienia tylko kamerą, można go usunąć.
- Zapisany poprawny kod EAN-13 / UPC-A / EAN-8 jest pokazany jako obrazek z cyframi i daje się zeskanować innym telefonem.
- Kod, którego nie da się narysować, jest pokazany jako sam numer.
- Testy z kroków 2 i 6 są napisane; `prd.md` zaktualizowane.
