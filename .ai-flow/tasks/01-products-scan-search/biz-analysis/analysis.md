# Analysis: M4 - produkty, skan, wyszukiwanie

## Problem
Użytkownicy (autor i ok. 50 znajomych) zapisują jedzenie per posiłek i porównują kcal oraz makroskładniki z dziennymi celami. Dziś nie mają obszaru produktów: wpisy powstają tylko z testowej listy produktów dostępnej w trybie debug, więc prawdziwego jedzenia nie da się zalogować. Potrzebne są: znajdowanie produktów (skan kodu kreskowego, wyszukiwanie po nazwie), własne produkty (prywatne lub udostępnione) oraz wiarygodna baza produktów zbudowana z Open Food Facts i poprawiana przez autora.

## Decisions
- **[scope]** M4 dostarczany w całości zgodnie z PRD: skan, wyszukiwanie po nazwie, własne produkty, baza z Open Food Facts. Rejected: dostarczenie tylko części. (Q1)
- **[scope]** Open Food Facts importowany do własnej bazy i okresowo synchronizowany; użytkownik zawsze korzysta z naszych danych, nigdy bezpośrednio ze źródła zewnętrznego. Rejected: wyszukiwanie OFF na żywo. (Q5, Q6)
- **[scope]** Do bazy trafiają wszystkie produkty z OFF, które mają kcal. (Q8, Q15)
- **[scope]** Produkt z OFF bez kcal trafia do raportu braków i jest niewidoczny dla użytkowników, dopóki autor nie uzupełni kcal. (Q12)
- **[scope]** Raport brakujących pól oraz mini aplikacja do ich uzupełniania są w M4. (Q9, Q10)
- **[scope]** Mini aplikacja i raport są tylko dla autora. (Q11)
- **[scope]** Atrybucja Open Food Facts (licencja ODbL) widoczna w ekranie informacji. (Q13)
- **[scope]** Obowiązują bez zmian reguły PRD: BR-001, BR-003 do BR-010, BR-014 (offline), NFR-001 (skan do 4 s online). (Q1)
- **[trade-off]** Własny produkt użytkownika ma pierwszeństwo przed produktem udostępnionym przez innego przy tym samym kodzie kreskowym. (Q2)
- **[trade-off]** Synchronizacja uruchamiana ręcznie przez autora zamiast harmonogramu: prostota i kontrola jakości przy małej skali, kosztem opóźnień aktualizacji. (Q7)
- **[trade-off]** Własna baza zamiast danych na żywo z OFF: stabilność i możliwość poprawek kosztem aktualności i pracy autora. (Q5, Q6)
- **[assumption]** Autor sam uzupełnia braki; zgoda na zależność od jednej osoby. (Q11, Q18)
- **[risk]** Dane z OFF bywają błędne - ustalono: import do własnej bazy, poprawki autora, brak bezpośredniego użycia źródła zewnętrznego. (Q5, Q9)
- **[risk]** Ponowny sync nie nadpisuje pól poprawionych ręcznie - ustalono: poprawki autora zostają. (Q14)
- **[risk]** Udostępnione produkty nie są moderowane - ustalono: złe dane poprawia autor. (Q16)
- **[risk]** Ręczny sync może być zaniedbany i dane się zestarzeją - ustalono: akceptowane przy obecnej skali. (Q7)
- **[risk]** Naruszenie licencji ODbL - ustalono: atrybucja w ekranie informacji. (Q13)

## Edge cases
- Kod kreskowy jest zarówno w prywatnym produkcie użytkownika, jak i w udostępnionym przez innego -> pokazywany jest własny produkt. (Q2)
- Dwa udostępnione produkty z tym samym kodem od różnych użytkowników -> skan pokazuje listę obu, użytkownik wybiera jeden. (Q20)
- Produkt nieznaleziony albo z brakującymi wartościami -> użytkownik wybiera: dodać własny produkt albo wpisać jedzenie bez produktu. (Q3)
- Wpis zapisany bez produktu, potem "dodaj produkt" -> powstaje prywatny własny produkt z wartości wpisu. (Q4, Q17)
- Produkt z OFF bez kcal przy imporcie -> w raporcie do uzupełnienia, niewidoczny dla użytkowników. (Q12)
- Ręczny sync przyniósł błędne lub niepełne dane -> dane zostają, autor poprawia je wg raportu; poprawione pola nie są nadpisywane przez kolejny sync. (Q9, Q14)
