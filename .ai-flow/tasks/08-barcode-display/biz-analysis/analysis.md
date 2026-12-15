# Analysis: Kod kreskowy produktu tylko do odczytu

## Problem
Kod kreskowy własnego produktu jest dziś zwykłym polem tekstowym w formularzu produktu: użytkownik może go wpisać i dowolnie edytować cyframi. Wpisany ręcznie numer łatwo pomylić, a sam ciąg cyfr nie wygląda jak kod kreskowy. Kod nie jest pokazywany nigdzie indziej (listy, karty produktów). Użytkownik chce, żeby numer nie był edytowalny i był widoczny jako kod kreskowy.

## Decisions
- **[scope]** W formularzu własnego produktu zapisany kod jest pokazany jako obrazek kodu kreskowego (paski) z numerem pod spodem, tylko do odczytu - wykonalne i czytelniejsze niż pole tekstowe. Rejected: sam obrazek bez cyfr, całkowite ukrycie kodu. (Q1)
- **[scope]** Kod dodaje się wyłącznie kamerką. Pole do wpisywania cyfr znika. (Q1, Q2)
- **[scope]** Zapisany kod można wyczyścić i zeskanować ponownie. Nadal brak wpisywania cyfr. Rejected: kod stały po zapisaniu. (Q3)
- **[trade-off]** Wybrano pewność odczytu z kamery kosztem możliwości wpisania kodu ręcznie - koniec z pomyłkami w cyfrach. Rejected: kamerka plus wpisanie ręczne. (Q2)

## Edge cases
- Produkt ma starszy kod, którego nie da się narysować jako kodu kreskowego (np. 10 cyfr, błędna cyfra kontrolna) -> pokazany sam numer tekstem, z opcją wyczyszczenia i ponownego zeskanowania (Q4)
