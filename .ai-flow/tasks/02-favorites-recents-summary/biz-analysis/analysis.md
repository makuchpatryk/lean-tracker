# Analysis: M5 - ulubione, ostatnie, kopiowanie posiłku, podsumowanie tygodnia

## Problem
Użytkownik codziennie loguje te same produkty i posiłki, a dziś musi za każdym razem szukać lub skanować. Brak ulubionych i listy ostatnich produktów, a kopiowania posiłku nie ma. Brakuje też widoku, jak wyglądał tydzień względem celów kcal i makroskładników. Głównym bólem jest szybkie powtarzanie wpisów (Q1).

## Decisions
- **[scope]** Ulubione: gwiazdka na liście produktów i w formularzu ilości; bez limitu liczby. (Q2, Q11)
- **[scope]** Ostatnie: 20 unikalnych produktów, posortowanych od ostatnio użytego; pozycja zmienia się przy zapisie nowego wpisu i przy edycji wpisu, nie przy kopiowaniu posiłku. Zapamiętywana jest ostatnia ilość i jednostka. (Q3, Q6)
- **[scope]** Kopiowanie posiłku: kopiowany jest jeden posiłek, na dowolny dzień i dowolny posiłek, także ten sam; kopie dopisują się do istniejących wpisów; przed kopiowaniem jest potwierdzenie. (Q6, Q7, Q14)
- **[scope]** Podsumowanie tygodnia: 7 ostatnich dni, wykres kcal z linią celu i średnią kcal; pod nim średnia dzienna białka, tłuszczu i węglowodanów obok celu makro. (Q8, Q9, Q10)
- **[out of scope]** Kopiowanie całego dnia; wchodzi tylko kopiowanie jednego posiłku. (Q13)
- **[out of scope]** Synchronizacja ulubionych i ostatnich z serwerem; w M5 działają lokalnie, sync w M6. (Q5)
- **[trade-off]** Ulubione i ostatnie działają lokalnie w M5 zamiast od razu z synchronizacją, kosztem braku danych na drugim urządzeniu do M6. (Q5)
- **[trade-off]** Ulubione i ostatnie zachowują wersję produktu z chwili użycia zamiast aktualnych danych z bazy. Stabilność dziennika kosztem braku automatycznych poprawek. (Q12)
- **[assumption]** Cele makroskładników z ustawień (FR-002) są zapisane i dostępne w podsumowaniu. (Q10)
- **[risk]** Błędne kopiowanie posiłku - ustalono: potwierdzenie przed kopiowaniem zamiast cofania po fakcie. (Q14)

## Edge cases
- Wpis zapisany bez produktu -> nie trafia do Ostatnich i nie da się go oznaczyć gwiazdką. (Q4)
- Kopiowanie do posiłku, który ma już wpisy -> kopie dopisują się, istniejące wpisy zostają. (Q6)
- Kopiowanie do tego samego posiłku tego samego dnia -> dozwolone, wpisy się duplikują. (Q7)
- Produkt poprawiony w bazie po użyciu -> wpisy w dzienniku, ulubione i ostatnie zachowują wersję z chwili użycia. (Q12)
