# Analysis: M8 - lokalizacja, dostępność, dystrybucja

## Problem
Funkcje M1-M7 działają, ale tylko lokalnie: znajomi nie mogą zainstalować aplikacji ani połączyć się z działającym API. Jest CI (lint, testy, kontrakt API), ale nie ma skanu sekretów, wdrożenia API, buildów mobilnych ani wysyłki do kanałów testowych. Język PL/EN, motyw i część etykiet dostępności już istnieją, ale nikt nie sprawdził ich z wymaganiami PRD. Po M8 aplikacja ma być instalowalna przez TestFlight i Google Play internal testing i działać z API w chmurze (Q1).

## Decisions
- **[scope]** M8 to jedno zadanie obejmujące całość z PRD: skan sekretów w CI, ręczne wdrożenie API (testy, migracje, obraz, Cloud Run), ręczne buildy mobilne z wysyłką do kanałów testowych, FR-017, dostępność i weryfikację NFR. Rejected: podział na 2-3 zadania. (Q2)
- **[scope]** Przegląd wszystkich ekranów z poprawkami: teksty PL/EN bez braków, czcionka do 200% bez ucinania, etykiety na wszystkich elementach interaktywnych, kontrast 4.5:1 w motywie jasnym i ciemnym. Braki są poprawiane w M8. Rejected: raport bez poprawek; ręczny test z TalkBack/VoiceOver. (Q3)
- **[scope]** Pierwszy import Open Food Facts do hostowanej bazy należy do M8, po zmierzeniu rozmiaru danych. Jeśli przekracza limit 500 MB, właściciel decyduje: podzbiór (np. rynek PL) albo płatny plan. Rejected: import poza M8. (Q8)
- **[scope]** M8 dostarcza krótką politykę prywatności i opis zbieranych danych wymagane przez kanały testowe. Testerzy zewnętrzni na iOS (TestFlight), Android przez wewnętrzny kanał Google Play. Właściciel publikuje politykę i zaprasza znajomych. Rejected: tylko testerzy wewnętrzni; polityka poza M8. (Q11)
- **[scope]** Skan sekretów obejmuje całą historię repozytorium i blokuje merge. Znane fałszywe alarmy (np. publiczny klucz anon, placeholdery dev) trafiają jawnie na listę wyjątków. Prawdziwy wyciek znaleziony przy pierwszym skanie wymaga rotacji klucza przez właściciela przed zamknięciem M8. Rejected: skan tylko zmian w PR; skan tylko bieżących plików. (Q10)
- **[out of scope]** Publiczne wydanie w sklepach, środowisko produkcyjne, monitoring i alerty, tablety i landscape, ikony i grafiki sklepowe poza minimum potrzebnym do uploadu, nowe funkcje. Zgodnie z PRD (tylko testy wewnętrzne, jedno środowisko `test`). (Q4)
- **[trade-off]** Migracje tylko do przodu, przed wdrożeniem API, bez automatycznego cofania bazy. Migracje mają być kompatybilne wstecz, żeby poprzednie API działało na nowym schemacie; przy awarii właściciel naprawia ręcznie - przy skali kilkudziesięciu osób. Rejected: kolejność deploy przed migracjami; dodatkowa ręczna akceptacja przed migracją. (Q7)
- **[trade-off]** NFR niespełniony w pomiarze blokuje zamknięcie M8, dopóki nie zostanie poprawiony albo świadomie zaakceptowany przez właściciela (zapis w PRD). Rejected: tylko raport; twarda bramka bez wyjątków. (Q9)
- **[assumption]** Konta i zasoby poza repozytorium (Apple Developer, Google Play, Google Cloud, hostowany Supabase z logowaniem Google/Apple) zakłada właściciel ręcznie według instrukcji dostarczonej w M8. Elementy niewymagające kont (CI, skan sekretów, dostępność, workflowy) są gotowe w M8. Kroki wymagające kont czekają, a zadanie nie jest zamknięte, dopóki nie zadziałają. Rejected: zamknięcie M8 bez prawdziwego wdrożenia. (Q6)
- **[assumption]** Prawdziwy identyfikator aplikacji poda właściciel przed pierwszym buildem. Dziś jest placeholder, a po pierwszym uploadzie nie da się go zmienić. (Q5)
- **[risk]** Pusta hostowana baza produktów: bez importu skan i wyszukiwanie nic nie znajdą, a pełny import może przekroczyć limit darmowego planu. Uzgodnione: pomiar rozmiaru przed importem i decyzja właściciela. (Q8)
- **[risk]** Recenzja Apple dla testerów zewnętrznych i wymóg polityki prywatności mogą opóźnić dystrybucję iOS. Uzgodnione: polityka jest częścią M8, zgłoszenie robi właściciel. (Q11)

## Edge cases
- Wdrożenie API pada po zastosowaniu migracji -> baza jest nowsza niż działające API; kolejne kroki workflow się nie wykonują, a poprzednie API nadal działa dzięki migracjom kompatybilnym wstecz; właściciel naprawia ręcznie lub wraca do poprzedniego obrazu (Q7)
- Konta lub sekrety jeszcze nie istnieją w trakcie M8 -> gotowe są elementy niezależne od kont, a pozostałe kroki wymagają działania właściciela i blokują zamknięcie zadania (Q6)
- Skan sekretów znajduje klucz w historii -> prawdziwy sekret jest rotowany przez właściciela; fałszywy alarm trafia na jawną listę wyjątków (Q10)
- Pomiar NFR (skan ≤ 4 s, zapis lokalny ≤ 300 ms, zimny start API ≤ 3 s) nie spełnia progu -> poprawka w M8 albo jawne odstępstwo zaakceptowane przez właściciela (Q9)
- Import Open Food Facts przekracza limit 500 MB -> import podzbioru albo płatny plan, decyzja właściciela (Q8)
- Identyfikator aplikacji nadal jest placeholderem w chwili buildu -> build do kanałów testowych nie rusza, dopóki właściciel nie poda prawdziwego identyfikatora (Q5)
