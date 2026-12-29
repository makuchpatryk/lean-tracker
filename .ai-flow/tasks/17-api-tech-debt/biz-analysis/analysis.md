# Analysis: 17-api-tech-debt

## Problem
Serwer Lean Tracker ma kilka słabych punktów, które dziś nie bolą użytkowników, ale mogą zaszkodzić przy późniejszych zmianach. Dotyczy to autora, który utrzymuje projekt i jako jedyny używa go teraz z prawdziwym kontem (Q1, Q6).

Jak jest dzisiaj:
- Globalny limit zapytań do Open Food Facts i pamięć jego odpowiedzi działają tylko w obrębie jednej instancji serwera. Praca na jednej instancji to świadoma decyzja.
- Serwer zapisuje użytkownika przy każdym zapytaniu, także przy samym odczycie. Ten sam krok odrzuca usunięte konta. Kosztu nikt nie zmierzył.
- Reguła, że usuwanie konta czeka na trwającą synchronizację, jest zapisana w dwóch miejscach. Obie kopie są zgodne, ale zmiana tylko jednej pozwoliłaby danym usuniętego konta zostać na serwerze.
- Telefon rejestruje i loguje się bezpośrednio u dostawcy logowania (Supabase), a przez API idzie tylko usunięcie konta. Zmiana dostawcy wymaga więc nowej wersji aplikacji.
- Dokumentacja architektury wymienia w API moduł logowania, którego nie ma.

## Decisions
- **[scope]** Globalny limit zapytań do Open Food Facts staje się wspólny dla wszystkich instancji - usuwa przeszkodę przed skalowaniem. Rejected: pozostawienie limitu w jednej instancji i opisanie warunku. (Q2)
- **[scope]** Wspólne są limit i 5-minutowa przerwa po zgłoszeniu przeciążenia. Liczby zostają: 30 wyszukiwań i 80 kodów na minutę. Rejected: zejście do 10 wyszukiwań; limit bez przerwy. (Q11)
- **[scope]** Całe logowanie przechodzi przez API i tylko API rozmawia z dostawcą logowania. Rejected: osobne zadanie; pozostawienie logowania w telefonie. (Q3)
- **[scope]** Przez API idą: rejestracja, logowanie hasłem, Google i Apple, reset i zmiana hasła, odświeżanie sesji, wylogowanie i potwierdzenie przed usunięciem konta - jeśli choć jedna część zostanie w telefonie, nadal będzie on zależał od dostawcy. Rejected: tylko e-mail i hasło; tylko rejestracja. (Q4)
- **[scope]** Serwer zapisuje użytkownika tylko wtedy, gdy go jeszcze nie zna. Stan konta sprawdza nadal przy każdym zapytaniu, więc usunięte konto jest odrzucane od razu. Rejected: rzadsze sprawdzanie. (Q5)
- **[scope]** Użytkownik trafia na naszą listę przy pierwszym wejściu po zalogowaniu, tak samo dla hasła, Google i Apple. Rejected: zapis przy rejestracji. (Q16)
- **[scope]** Reguła blokady między synchronizacją a usuwaniem konta jest zapisana w jednym miejscu, a automatyczny test pilnuje, że usuwanie czeka na trwającą synchronizację. (Q14)
- **[scope]** Logowanie ma własny limit prób na adres sieciowy i konto. Dostawca dostaje prawdziwy adres użytkownika, żeby jego limity nadal działały osobno dla każdego. (Q9)
- **[scope]** Poprawiamy całą dokumentację, której dotyka zmiana: architekturę, opis działania, wymagania, wdrożenie i politykę prywatności (hasło przechodzi przez nasz serwer, licznik prób używa adresu sieciowego). Dokumentacja wyjaśnia też, kiedy powstaje użytkownik. Rejected: poprawa samego błędnego wpisu. (Q15)
- **[out of scope]** Pamięć odpowiedzi Open Food Facts zostaje osobna w każdej instancji. (Q2)
- **[out of scope]** Ekrany, komunikaty, maile i sposoby logowania nie zmieniają się. (Q7)
- **[out of scope]** Uzyskanie zgody Open Food Facts na 30 wyszukiwań na minutę to osobna sprawa przed publicznym startem. (Q11)
- **[trade-off]** Serwer zostaje przy jednej instancji mimo wspólnego limitu - zwiększenie będzie później świadomą zmianą ustawienia. (Q12)
- **[trade-off]** Jedno wydanie zamiast dwóch etapów, choć trudniej będzie znaleźć przyczynę ewentualnej awarii. Rejected: najpierw małe poprawki, potem logowanie. (Q13)
- **[assumption]** Z aplikacji korzysta tylko autor, więc można wymagać nowej wersji i ponownego logowania. (Q6)
- **[risk]** Hasła przechodzą przez nasz serwer - haseł i sesji nigdy nie zapisujemy ani nie logujemy. (Q17)
- **[risk]** Gdy API nie działa, nikt nowy się nie zaloguje - zaakceptowane, bez awaryjnego wejścia bezpośrednio u dostawcy. Przed wydaniem autor sprawdza na telefonie każdy sposób logowania. (Q17)

## Edge cases
- Sesja wymaga odświeżenia, a API lub dostawca logowania nie odpowiada -> użytkownik zostaje zalogowany, dziennik działa jak offline, telefon ponawia próby. (Q8)
- Dostawca jednoznacznie odmawia odświeżenia sesji, np. po usunięciu konta -> użytkownik jest wylogowany. (Q8)
- Usługa licząca próby logowania nie odpowiada -> logowanie działa dalej, zostaje ochrona po stronie dostawcy. (Q10)
- Jedna osoba masowo próbuje się logować -> limit zatrzymuje ją, a pozostali logują się normalnie. (Q9)
- Ktoś założył konto, ale nie potwierdził e-maila -> konto widać tylko u dostawcy, na naszej liście go nie ma. (Q16)
- Usuwanie konta w trakcie synchronizacji -> usuwanie czeka na jej koniec i nie zostawia danych. (Q14)
