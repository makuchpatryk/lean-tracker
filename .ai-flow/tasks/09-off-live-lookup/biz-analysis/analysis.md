# Analysis: OFF live lookup

## Problem
Pełny import Open Food Facts trzymany na serwerze w tabeli `products` zajmuje dużo miejsca i może przekroczyć limit darmowego Supabase (500 MB). Autor musi ręcznie uruchamiać import i poprawiać luki (`offsync --report` / `--fix`). Zmiana: produkty OFF nie są trzymane na serwerze, tylko pobierane na żywo przy szukaniu i skanie; wyniki trafiają do cache na telefonie. Produkty własne i udostępnione zostają bez zmian.

## Decisions
- **[scope]** Szukanie po nazwie i skan: przy działającej sieci wyniki OFF pobierane na żywo przez API - tak jak dziś, tylko źródłem jest OFF, a nie nasza baza. (Q4)
- **[scope]** Na telefonie w cache trafia cała lista produktów OFF zwróconych przez szukanie lub skan, nie tylko te wybrane przez użytkownika. (Q2, Q12)
- **[scope]** Cache OFF ma limit liczby produktów; po przekroczeniu znikają te użyte najdawniej. Ulubione, ostatnie i produkty z wpisów dziennika nie wypadają. (Q13)
- **[scope]** Szukanie po nazwie bez sieci przeszukuje też cache OFF, obok ulubionych, ostatnich i własnych. (Q14)
- **[scope]** Cache OFF jest lokalny dla urządzenia i nie synchronizuje się między urządzeniami. (Q6)
- **[scope]** Produkt OFF z cache jest odświeżany przy następnym użyciu, gdy jest sieć. (Q5)
- **[out of scope]** Pełny import OFF, wiersze `source = off` na serwerze i narzędzie `offsync` przestają być używane i są usuwane. Produkty własne i udostępnione zostają. (Q10)
- **[out of scope]** Wpis w dzienniku nadal kopiuje snapshot produktu; zmiana produktu w OFF nie zmienia historii. (Q5)
- **[trade-off]** Mała baza serwera i brak importu kosztem tego, że nowego produktu OFF, którego nie ma w cache, nie znajdzie się bez sieci. (Q11)
- **[trade-off]** Cache całej listy daje więcej produktów dostępnych offline kosztem większej ilości danych na telefonie, stąd limit. (Q12, Q13)
- **[assumption]** Produkt OFF bez nazwy albo kcal jest ukryty, tak jak dziś, do czasu poprawy przez autora. (Q7)
- **[risk]** Każde szukanie i skan idzie do OFF na żywo, więc duży ruch może dać blokadę przez limity i zasady użycia OFF - przyjęte, obserwujemy. (Q9)

## Edge cases
- Produkt OFF bez nazwy albo bez kcal -> ukryty w wynikach; przy skanie user widzi formularz własnego produktu z kodem. (Q7)
- Sieć jest, OFF nie odpowiada (błąd, timeout) -> wyniki własne, ulubione, ostatnie i z cache, z komunikatem, że wyniki OFF są chwilowo niedostępne. (Q8)
- Brak sieci, skan produktu z cache -> działa. (Q11, Q12)
- Brak sieci, skan produktu spoza cache -> "lookup unavailable": szukaj lokalnie albo dodaj własny produkt. (Q11)
- Brak sieci, szukanie po nazwie -> wyniki z ulubionych, ostatnich, własnych i z cache OFF; produktów OFF spoza cache brak. (Q14)
- Produkt OFF zmienił wartości lub nazwę po zapisaniu w cache -> przy następnym użyciu online cache się odświeża; stare wpisy w dzienniku zostają bez zmian. (Q5)
- Cache osiągnął limit -> przy nowych wynikach znikają produkty OFF użyte najdawniej; ulubione, ostatnie i produkty z wpisów zostają. (Q13)
