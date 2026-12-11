# Analysis: M6 - synchronizacja

## Problem
Dziś wpisy dziennika, ulubione i ostatnie żyją tylko na telefonie. Własne produkty są wysyłane na serwer jednorazowo, bez ponawiania. Cele są edytowalne tylko online. Zgubienie lub zmiana telefonu albo reinstalacja oznacza utratę danych. Drugie urządzenie startuje z pustym dziennikiem i dostaje tylko cele. Ten sam użytkownik nie może prowadzić jednego dziennika na kilku urządzeniach. Główny ból: dane mają przetrwać zmianę telefonu i być wspólne na wielu urządzeniach (Q1).

## Decisions
- **[scope]** Synchronizowane są wpisy dziennika, własne produkty, ulubione, ostatnie i cele dzienne. Cele stają się edytowalne offline i synchronizują się jak reszta. (Q2)
- **[scope]** Nowe urządzenie lub reinstalacja: po zalogowaniu od razu pobiera się ostatnie 7 dni historii. Starsza historia pobiera się potem w tle, gdy jest sieć. Rejected: cała historia przed wejściem do aplikacji; tylko N dni bez reszty. (Q3, Q4, Q22)
- **[scope]** Dzień starszy niż 7 dni, którego nie ma jeszcze na telefonie, jest dociągany przy otwarciu (online) i zapisywany lokalnie. Podsumowanie tygodnia zachowuje się tak samo. (Q5, Q6)
- **[scope]** Status synchronizacji jest widoczny jako dyskretny wskaźnik przy niewysłanych zmianach lub błędzie. W Ustawieniach jest „Ostatnia synchronizacja: …” i przycisk „Synchronizuj teraz”. Rejected: całkowicie niewidoczna synchronizacja; status tylko w Ustawieniach. (Q7)
- **[scope]** Kiedy działa synchronizacja:
  - wysyłka zaraz po zmianie,
  - pobieranie przy starcie aplikacji, przy powrocie aplikacji na pierwszy plan i przy powrocie sieci,
  - pobieranie po „Synchronizuj teraz”.

  Drugie urządzenie widzi zmiany po otwarciu aplikacji. Rejected: odświeżanie cykliczne, push na żywo. (Q10)
- **[scope]** Ręczne wylogowanie najpierw próbuje synchronizacji. Gdy zostają niewysłane zmiany, pokazuje dialog „Masz N niewysłanych zmian. Wylogowanie bez sync je usunie” z przyciskami Anuluj i „Wyloguj mimo to”. (Q8)
- **[scope]** Po ręcznym wylogowaniu lokalne dane użytkownika są usuwane z telefonu. Ponowne logowanie działa jak na nowym urządzeniu. (Q9)
- **[scope]** Pierwsza synchronizacja po aktualizacji do M6 wysyła całą lokalną historię: wpisy, własne produkty, ulubione i ostatnie. (Q11)
- **[scope]** Konflikt jest rozstrzygany na poziomie całego rekordu: wygrywa późniejsza zmiana. Dotyczy to też konfliktu edycji z usunięciem, więc późniejsza edycja przywraca usunięty wpis. Rejected: „usunięcie zawsze wygrywa”. (Q13, Q20)
- **[scope]** „Późniejsza” liczona jest według czasu zmiany na telefonie. Czas późniejszy niż czas serwera jest przycinany do „teraz”. Rejected: czas dotarcia na serwer; czas z telefonu bez korekty. (Q14)
- **[out of scope]** Poza zakresem M6:
  - odświeżanie na żywo (push),
  - ręczne rozwiązywanie konfliktów,
  - historia zmian i przywracanie usuniętych,
  - lista urządzeń i zdalne wylogowanie. (Q12)
- **[trade-off]** Wygrywa cały rekord zamiast łączenia pól, bo jest prościej i przewidywalnie, a konflikty przy jednym użytkowniku są rzadkie. (Q20)
- **[trade-off]** 7 dni od razu, a reszta w tle, zamiast pełnej historii przed startem. Dzięki temu nowe urządzenie szybko jest gotowe do pracy. (Q4, Q22)
- **[assumption]** Skala jest mała: garstka użytkowników (znajomi) i mały wolumen danych. (Q21)
- **[risk]** Przegrana zmiana w konflikcie znika bez informacji. Akceptowane. (Q21)
- **[risk]** „Wyloguj mimo to” kasuje niewysłane zmiany. Akceptowane jako świadomy wybór po ostrzeżeniu. (Q21)

## Edge cases
- Zły zegar telefonu (czas z przyszłości) -> czas zmiany przycinany do czasu serwera, więc zły zegar nie wygrywa w nieskończoność (Q14)
- Ten sam produkt dodany do ulubionych na dwóch urządzeniach -> jedna pozycja; dodanie na A i usunięcie na B -> wygrywa późniejsza akcja (Q15)
- Ostatnie używane na kilku urządzeniach -> wspólna lista. Dla każdego produktu wygrywa najnowsze użycie (z jego ilością i jednostką), a lista zawiera 20 najnowszych (Q16)
- Własny produkt usunięty na A, a na B offline użyty w ulubionych, ostatnich lub nowych wpisach -> wpisy zostają (mają własną kopię wartości). Produkt znika z wyszukiwania, ulubionych i ostatnich na obu urządzeniach (Q17)
- Serwer odrzuca pojedynczą zmianę -> tylko ta zmiana jest odrzucona, a reszta idzie dalej. Wersja z serwera zastępuje lokalną albo zmiana znika, gdy rekordu nie ma na serwerze. Wskaźnik pokazuje „Nie udało się zsynchronizować 1 zmiany” (Q18)
- Sesja wygasła sama, a na telefonie są niewysłane zmiany -> zmiany zostają i aplikacja prosi o ponowne logowanie. Po zalogowaniu tym samym kontem zmiany się wysyłają (Q19)
- Dzień lub tydzień starszy niż 7 dni otwierany offline, zanim dociągnie się w tle -> komunikat „Brak połączenia — ten dzień nie jest jeszcze na urządzeniu”, bez częściowych sum (Q5, Q6, Q22)
- Wpis usunięty na A, później edytowany offline na B -> edycja wygrywa i wpis wraca (Q13)
