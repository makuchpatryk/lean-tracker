# Privacy policy / Polityka prywatności

Lean Tracker, a calorie and macro tracker. Version for the internal test channels (TestFlight, Google Play internal testing).
Last updated / Ostatnia aktualizacja: **{{DATE}}**

> **Owner to fill in before publishing / do uzupełnienia przez właściciela przed publikacją:** replace `{{CONTACT_NAME}}`, `{{CONTACT_EMAIL}}` and `{{DATE}}`, then publish this file at a public URL (for example GitHub Pages) and give that URL to the stores.
> Zastąp `{{CONTACT_NAME}}`, `{{CONTACT_EMAIL}}` i `{{DATE}}`, opublikuj plik pod publicznym adresem (np. GitHub Pages) i podaj ten adres w sklepach.

- [English](#english)
- [Polski](#polski)

---

## English

### Who is responsible

The app is a private project of **{{CONTACT_NAME}}**, who decides why and how your data is processed (the data controller). Contact: **{{CONTACT_EMAIL}}**.

### What data the app handles

| Data | Why | Where it is kept |
| --- | --- | --- |
| Email address and password, or the Google / Apple account identifier you sign in with | To create your account and sign you in | Supabase Auth (hosted). Your password goes through our server (Google Cloud) to Supabase each time you sign in; our server does not store or log it. Supabase stores it as a hash. |
| Daily goals (kcal, protein, fat, carbohydrates) | To show what is left for the day | Your phone, and the server for sync |
| Diary entries: the product name, brand, nutrition values, quantity, meal, date | To keep your food diary and the weekly summary | Your phone, and the server for sync |
| Your own products, favorites and recently used products | To add food quickly | Your phone, and the server for sync. An own product is private unless you mark it as shared; a shared product is visible to other users of the app (name, brand, nutrition values, barcode). |
| Meal reminder times | To show daily notifications | **Only on your phone.** They are not sent to the server. |
| Barcode scans | To find a product | The camera image is processed on the phone and is **not stored or sent**. Only the barcode number is sent to the server to look the product up. |
| Technical data of requests (IP address, time, which function of the service was called and with what result, your account identifier; not your email) | To run and protect the service and to find errors | Logs of the hosting providers (Google Cloud, Supabase) for a limited time; in Google Cloud up to 30 days |
| Request counters per account (your account identifier and a count) | To limit how often one account can sync or search, so one account cannot slow the service for the others | Upstash (EU); a counter expires within a minute |
| Sign-in attempts: your network (IP) address, a hash of your email address and a count | To stop someone from guessing passwords | Upstash (EU); expires within 15 minutes |
| A started sign-in with Google, Apple or a link from an email: random keys, without your name or email | To make sure that a sign-in link works only on the phone that asked for it | Upstash (EU); deleted when the link is used, at most after 10 minutes |

The app has **no analytics, no advertising, no tracking and no third-party SDKs that collect data**. Product data comes from Open Food Facts (open database, ODbL). When you search by name or scan a barcode, our server asks Open Food Facts for it: the server sends the words you typed (from 3 characters on) and the barcode, and nothing that identifies you or your account; the request leaves our server, not your phone. Products the server gets back are kept on your phone, in a cache of up to 10 000 products, for offline use; the server does not store them. The cache is deleted when you sign out or delete your account.

### Who processes the data

- **Supabase** (database and sign-in; it also gets your IP address from our server, to limit sign-in attempts), **Google Cloud Run** (the API), **Upstash** (a Redis service in the EU that counts requests and sign-in attempts to protect the service from abuse and keeps a started sign-in for up to 10 minutes; it holds your account identifier, or for sign-in your IP address and a hash of your email, with counters that expire within 15 minutes, and none of your diary, products or goals), **Google** or **Apple** if you choose to sign in with them.
- **Open Food Facts** (a non-profit open food database) receives the search words and barcodes you look up, from our server, without your identity.
- Data is not sold and not given to anyone else.

### How long we keep it

Until you delete your account. Sign-in tokens live on your phone until you sign out. The technical logs of our server, which hold your account identifier, are deleted after at most 30 days; this also applies after you delete your account, so they can outlive it by up to 30 days.

### Your rights

- **Delete your data:** Settings → Delete account. After you confirm your identity, all your rows on the server and your sign-in account are deleted, and the data on the phone is erased; only the technical logs stay for up to 30 days (see above). This cannot be undone.
- **Access, correction, a copy of your data, objection, a complaint** to your data protection authority (in Poland: the President of the Personal Data Protection Office, UODO): write to **{{CONTACT_EMAIL}}**.

### Changes

A change of this policy is published at this address with a new date.

---

## Polski

### Kto odpowiada

Aplikacja jest prywatnym projektem: **{{CONTACT_NAME}}** decyduje, po co i jak przetwarzane są Twoje dane (administrator danych). Kontakt: **{{CONTACT_EMAIL}}**.

### Jakie dane przetwarza aplikacja

| Dane | Po co | Gdzie są przechowywane |
| --- | --- | --- |
| Adres e-mail i hasło albo identyfikator konta Google / Apple, którym się logujesz | Założenie konta i logowanie | Supabase Auth (hosting). Przy każdym logowaniu hasło przechodzi przez nasz serwer (Google Cloud) do Supabase; nasz serwer go nie zapisuje ani nie loguje. Supabase przechowuje je jako skrót. |
| Dzienne cele (kcal, białko, tłuszcz, węglowodany) | Pokazanie, ile zostało do końca dnia | Telefon oraz serwer (synchronizacja) |
| Wpisy w dzienniku: nazwa produktu, marka, wartości odżywcze, ilość, posiłek, data | Prowadzenie dziennika i tygodniowe podsumowanie | Telefon oraz serwer (synchronizacja) |
| Własne produkty, ulubione i ostatnio używane | Szybkie dodawanie jedzenia | Telefon oraz serwer (synchronizacja). Własny produkt jest prywatny, dopóki go nie udostępnisz; udostępniony produkt widzą inni użytkownicy aplikacji (nazwa, marka, wartości odżywcze, kod kreskowy). |
| Godziny przypomnień o posiłkach | Codzienne powiadomienia | **Tylko na telefonie.** Nie są wysyłane na serwer. |
| Skany kodów kreskowych | Znalezienie produktu | Obraz z kamery jest przetwarzany na telefonie i **nie jest zapisywany ani wysyłany**. Na serwer trafia tylko numer kodu, aby wyszukać produkt. |
| Dane techniczne żądań (adres IP, czas, wywołana funkcja usługi i jej wynik, identyfikator Twojego konta; bez adresu e-mail) | Działanie i ochrona usługi oraz szukanie błędów | Logi dostawców hostingu (Google Cloud, Supabase) przez ograniczony czas; w Google Cloud do 30 dni |
| Liczniki żądań na konto (identyfikator konta i liczba) | Ograniczenie, jak często jedno konto może synchronizować lub wyszukiwać, aby jedno konto nie spowalniało usługi innym | Upstash (UE); licznik wygasa w ciągu minuty |
| Próby logowania: adres sieciowy (IP), skrót adresu e-mail i liczba prób | Ochrona przed zgadywaniem haseł | Upstash (UE); wygasa w ciągu 15 minut |
| Rozpoczęte logowanie przez Google, Apple lub link z e-maila: losowe klucze, bez imienia i adresu e-mail | Pewność, że link do logowania zadziała tylko na telefonie, który o niego poprosił | Upstash (UE); usuwane po użyciu linku, najpóźniej po 10 minutach |

Aplikacja **nie ma analityki, reklam, śledzenia ani zewnętrznych SDK zbierających dane**. Dane o produktach pochodzą z Open Food Facts (otwarta baza, licencja ODbL). Gdy szukasz po nazwie albo skanujesz kod kreskowy, nasz serwer pyta o nie Open Food Facts: wysyła wpisane przez Ciebie słowa (od 3 znaków) i kod kreskowy, bez niczego, co identyfikuje Ciebie lub Twoje konto; zapytanie wychodzi z naszego serwera, nie z telefonu. Produkty, które serwer dostanie z powrotem, zostają na telefonie w pamięci podręcznej do 10 000 produktów, do pracy offline; serwer ich nie przechowuje. Pamięć podręczna jest usuwana, gdy się wylogujesz lub usuniesz konto.

### Kto przetwarza dane

- **Supabase** (baza danych i logowanie; dostaje też od naszego serwera Twój adres IP, aby ograniczać próby logowania), **Google Cloud Run** (API), **Upstash** (usługa Redis w UE, która zlicza żądania i próby logowania, aby chronić usługę przed nadużyciami, i przechowuje rozpoczęte logowanie do 10 minut; ma identyfikator Twojego konta, a przy logowaniu adres IP i skrót adresu e-mail, z licznikami wygasającymi w ciągu 15 minut, a nie Twój dziennik, produkty ani cele), a po wybraniu logowania także **Google** lub **Apple**.
- **Open Food Facts** (otwarta baza produktów spożywczych, fundacja non-profit) otrzymuje od naszego serwera wpisane przez Ciebie frazy i kody kreskowe, bez Twojej tożsamości.
- Dane nie są sprzedawane ani przekazywane nikomu innemu.

### Jak długo je przechowujemy

Do usunięcia konta. Token logowania jest na telefonie do wylogowania. Logi techniczne naszego serwera, które zawierają identyfikator Twojego konta, są usuwane najpóźniej po 30 dniach; dotyczy to także usuniętego konta, więc mogą istnieć do 30 dni po jego usunięciu.

### Twoje prawa

- **Usunięcie danych:** Ustawienia → Usuń konto. Po potwierdzeniu tożsamości usuwane są wszystkie Twoje dane na serwerze i konto logowania, a dane na telefonie są kasowane; tylko logi techniczne zostają do 30 dni (patrz wyżej). Tego nie da się cofnąć.
- **Dostęp, poprawienie, kopia danych, sprzeciw, skarga** do organu ochrony danych (w Polsce: Prezes Urzędu Ochrony Danych Osobowych, UODO): napisz na **{{CONTACT_EMAIL}}**.

### Zmiany

Zmiana polityki jest publikowana pod tym adresem z nową datą.
