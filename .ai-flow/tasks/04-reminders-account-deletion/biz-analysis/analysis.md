# Analysis: M7 - przypomnienia i usuwanie konta

## Problem
Aplikacja nie ma dziś ani przypomnień o logowaniu posiłków, ani możliwości usunięcia konta. Brak przypomnień utrudnia regularność wpisów (cel: min. 5 z 7 dni w tygodniu). Brak usuwania konta w aplikacji to luka wobec RODO: użytkownik nie może sam skasować swoich danych. W Ustawieniach są dziś tylko cele, informacja o języku i motywie, synchronizacja i wylogowanie (Q1).

## Decisions
- **[scope]** M7 to jedno zadanie: przypomnienia (do 3 dziennych, lokalne powiadomienia, stały tekst PL/EN) oraz usuwanie konta w aplikacji (natychmiastowe, nieodwracalne, z ponownym uwierzytelnieniem, kasuje też współdzielone produkty użytkownika, wymaga sieci). (Q1)
- **[scope]** Godziny przypomnień są tylko na danym telefonie i nie synchronizują się. Nowe urządzenie startuje bez przypomnień. Rejected: godziny wspólne dla konta. (Q2)
- **[scope]** Przypomnienie przychodzi zawsze o ustawionej godzinie, także gdy dziś są już wpisy. Rejected: pomijanie, gdy dziś coś zapisano. (Q3)
- **[scope]** Wylogowanie i usunięcie konta kasują przypomnienia razem z lokalnymi danymi: powiadomienia są anulowane, godziny czyszczone. Po ponownym logowaniu przypomnienia ustawia się od nowa. Rejected: przypomnienia zostają po wylogowaniu. (Q4)
- **[trade-off]** Usuwanie konta zgodnie z PRD: natychmiast, nieodwracalnie, bez eksportu danych, bez okresu karencji, tylko online - dla prostoty i zgodności z RODO przy skali kilkudziesięciu znajomych. Rejected: okres karencji z możliwością cofnięcia. (Q9)
- **[risk]** System (oszczędzanie baterii, tryby skupienia) może opóźnić lub wyciszyć przypomnienia. Akceptowane: przypomnienie to pomoc, nie alarm, bez gwarancji dokładności co do minuty. Godziny liczone wg lokalnego czasu telefonu. Rejected: wymaganie dokładnych alarmów. (Q10)

## Edge cases
- Dodanie przypomnienia przy wyłączonych powiadomieniach systemowych -> godzina się zapisuje, a ekran pokazuje komunikat z przyciskiem do ustawień systemu. Po włączeniu zgody przypomnienia działają bez ponownej konfiguracji (Q7)
- Usuwanie konta: dane skasowane, ale usunięcie użytkownika w Auth się nie powiodło -> błąd z możliwością ponowienia, dane na telefonie zostają do udanego usunięcia; ponowienie dokańcza kasowanie, a brak danych na serwerze liczy się jako sukces (Q5)
- Konto usunięte na telefonie A, a telefon B ma lokalne dane i ewentualne niewysłane zmiany -> B przy następnym kontakcie z serwerem wykrywa brak konta, czyści lokalne dane bez dialogu o niewysłanych zmianach, wraca do logowania z krótkim komunikatem (Q6)
- Ponowne uwierzytelnienie przed usunięciem anulowane lub z błędnym hasłem -> powrót do dialogu, nic nie usunięte. Logowanie na inne konto niż bieżące -> odrzucone komunikatem „To nie jest Twoje konto”, usuwane może być tylko bieżące konto (Q8)
