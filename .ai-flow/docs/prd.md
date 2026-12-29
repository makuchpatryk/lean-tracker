# Lean Tracker — PRD

**Version:** 1.2 | **Date:** 2026-11-27 | **Status:** Ready for implementation

# Part I — Business

## 1. Problem & Goal
- **Who has the problem:** The author and a small group of friends (about 50 users at most) who want to track daily calorie and macronutrient intake against personal daily limits.
- **Current solution / workaround:** None. The group does not count calories today.
- **Cost of the problem:** N/A — confirmed by user.
- **Goal / target outcome:** Own mobile app (Android and iOS) that counts kcal, protein, fat and carbohydrates every day against user-defined daily limits, with fast product entry through barcode scan, favorites, recent products and quick add.
- **Why now:** N/A — confirmed by user.

## 2. Value Proposition
- **For:** the author and friends invited to internal testing.
- **Who need:** to log meals fast and see remaining daily kcal and macros.
- **The product:** Lean Tracker is a mobile calorie and macro diary with barcode scanning, favorites, recents, offline mode.
- **Unlike current solution:** there is no current solution; the product is owned by the author, has no ads, no payments and no premium tier.

## 3. Users & Roles
| Role / Persona | Goals | Pays / Uses | Permissions |
|----------------|-------|-------------|-------------|
| User (single role) | Log food, track daily kcal and macros against own limits, view last 7 days | Uses; does not pay. The author bears all costs | Reads and writes only own data. Reads shared own-products created by others. No admin role exists |

## 4. Business Model & Monetization
- **Revenue model:** None. The project has no revenue; the author pays all costs.
- **Pricing:**
| Tier | Price | Billing period | Includes | Limits |
|------|-------|----------------|----------|--------|
| Single free tier | 0 PLN | N/A | All MVP features | None |
- **Trial / free plan:** The app is free for all users.
- **Refunds / cancellation:** N/A — no payments exist.
- **Cost drivers:**
  - Variable: none in the MVP.
  - Fixed: Apple Developer Program (99 USD per year), Google Play developer account, Google Cloud Run (within free tier expected), Supabase Free plan (0 USD).

## 5. Business Rules

### BR-001: Single role, data isolation
- **Rule:** The system must allow a user to read, create, update and delete only the data that user owns. The system must not expose any other user's diary entries, meals, goals, favorites, recents or settings.
- **Applies to:** User; all entities except shared products.
- **Exceptions:** Own products with `is_shared = true` are readable by all authenticated users (see BR-009).

### BR-002: Daily goals set manually
- **Rule:** The user must set four daily goals manually: kcal, protein (g), fat (g), carbohydrates (g). The system must not calculate goals from body data. The system must not collect weight, height, age or sex. While the user types the kcal goal, the form may suggest the three macro goals as a typical share of that energy (20% protein, 30% fat, 50% carbohydrates); this uses no body data, and the user can change every suggested value.
- **Applies to:** User.
- **Exceptions:** None.

### BR-003: Goal and quantity limits
- **Rule:** Daily kcal goal must be an integer from 500 to 10000. Daily protein, fat and carbohydrate goals must be integers from 0 to 1000. Entry quantity must be a number from 0.1 to 10000 with at most one decimal place. Product values per 100 g or 100 ml must be numbers from 0 to 9999 for kcal and from 0 to 100 for protein, fat and carbohydrates.
- **Applies to:** User input and imported products.
- **Exceptions:** None.

### BR-004: Diary day boundary
- **Rule:** A diary day must start at 00:00 and end at 23:59:59 in the local time zone of the user device. An entry belongs to the day stored in its `entry_date` field, chosen by the user (default: current local date).
- **Applies to:** Diary entries.
- **Exceptions:** None.

### BR-005: Meals
- **Rule:** Every diary entry must belong to exactly one meal of the user's list. A new user starts with five meals, in this order: Breakfast, Second breakfast, Lunch, Afternoon snack, Dinner (ids `breakfast`, `second_breakfast`, `lunch`, `snack`, `dinner`). The user may add a custom meal, rename any meal (a default one too), change the order and delete any meal but the last. The list has 1 to 10 meals; a name has 1 to 40 characters after trimming. Deleting a meal moves its entries to a meal the user picks, so no entry is lost. The list is synchronized with the account (FR-013, FR-018).
- **Applies to:** Diary entries, meal list.
- **Exceptions:** An entry whose meal is not in the list (for example, deleted on another phone) is shown under the first meal of the list; the entry itself is not changed.

### BR-006: Units
- **Rule:** The user must enter the quantity of an entry in the product base unit (`g` or `ml`) or in `serving`. The unit `serving` must be available only if the product has `serving_size` defined. Nutrition per entry must be calculated as `value_per_100 * quantity_in_base_unit / 100`, where `quantity_in_base_unit = quantity * serving_size` for `serving`. The system must not convert between g and ml.
- **Applies to:** Diary entries.
- **Exceptions:** None.

### BR-007: Entry nutrition snapshot
- **Rule:** On saving an entry, the system must copy product name, base unit and values per 100 g/ml into the entry. Later changes to the product must not change existing entries. When an own product is edited (name, unit, values per 100 or serving size) or deleted, the entries logged from it keep their copied name and values but stop being tied to the product: they become entries typed in by hand (`source = manual`, no `source_ref`), and the user can change their values. These entries get a new `updated_at` and are synchronized.
- **Applies to:** Diary entries.
- **Exceptions:** None.

### BR-008: Product not found by barcode
- **Rule:** If a scanned barcode has no product in Open Food Facts and no own product with that barcode visible to the user, the system must open the add-product form with the barcode pre-filled. The user must enter name and values per 100 g/ml manually. The form has the switch "Save as a product" (on by default): on, it saves a new own product (FR-008); off, nothing is stored as a product, the name is optional and the values are used only for the entry being logged. The add-product button is always available on the add-entry screen, not only after a failed search or scan.
- **Applies to:** Barcode scan, add-entry screen.
- **Exceptions:** None.

### BR-009: Own-product visibility
- **Rule:** An own product must be private by default (`is_shared = false`). The author must be able to switch `is_shared` per product at any time. A shared product must be visible in name search and barcode lookup for all authenticated users. Only the author may edit or delete a product. Setting `is_shared = false` must remove the product from other users' search results; entries already saved by other users must remain unchanged (BR-007).
- **Applies to:** Own products.
- **Exceptions:** None.

### BR-010: Favorites and recents
- **Rule:** The user must be able to mark any product as favorite. The system must keep a list of the 20 most recently used unique products per user, ordered by last use descending. Using a product in a diary entry must update its recent position.
- **Applies to:** User.
- **Exceptions:** None.

### BR-014: Offline operation
- **Rule:** The app must allow, without network: creating, editing and deleting diary entries; viewing the diary and weekly summary; managing favorites; viewing recents; creating and editing own products; viewing products stored locally. The app must require network for: login, barcode lookup of products not stored locally, name search in Open Food Facts and shared products, account deletion. Offline changes must be synchronized when network returns. On conflict, the change with the latest `updated_at` must win.
- **Applies to:** App.
- **Exceptions:** None.

### BR-015: Weekly summary
- **Rule:** The weekly summary must show total kcal per day for the current day and the 6 days before it, the daily kcal goal as a reference line, and the average kcal over those 7 days. Days without entries must count as 0 kcal in the chart and must be excluded from the average.
- **Applies to:** User.
- **Exceptions:** If all 7 days have no entries, the average must display `—`.

### BR-016: Reminders
- **Rule:** The user must be able to set from 0 to 3 daily reminder times. Reminders must be local device notifications with fixed text. The system must not use server push.
- **Applies to:** User.
- **Exceptions:** None.

### BR-017: Account deletion
- **Rule:** The user must be able to permanently delete the account and all associated data in the app. Deletion must be immediate and irreversible. Shared own products of the deleted user must be deleted as well.
- **Applies to:** User.
- **Exceptions:** None.

## 6. Business Processes

### BP-001: Add product by barcode
1. User opens the add-entry screen and taps scan.
2. App scans the barcode.
3. App looks up the barcode through the API (own and shared products, then Open Food Facts, asked live) and in local storage (own products, favorites, recents and the cache of Open Food Facts products, which also answers when the API or Open Food Facts does not).
4. App shows product with default quantity and a preselected meal.
5. User confirms quantity, unit, meal and date.
6. App saves the entry (BR-007) and updates recents (BR-010).
- **Statuses & allowed transitions:** N/A.
- **Exceptions:** product not found → BR-008; network missing and product not stored locally → error `OFFLINE_LOOKUP_UNAVAILABLE` with option to use name search of local products or add own product; scan permission denied → message with link to system settings.
- **Related rules:** BR-006, BR-007, BR-008, BR-010, BR-014.

### BP-002: Add product by name search
1. User types at least 2 characters.
2. App shows local products (favorites and recents first), then API results (own, shared, Open Food Facts); every Open Food Facts result is cached on the phone.
3. User selects product and continues as in BP-001 step 5.
- **Exceptions:** no results → option to add own product; offline → only local results.
- **Related rules:** BR-009, BR-010, BR-014.

### BP-003: Quick add from favorites or recents
1. User opens add-entry screen.
2. App shows tabs Favorites and Recents.
3. User taps product; app shows quantity form with last used quantity and unit pre-filled.
4. User confirms; app saves entry.
- **Related rules:** BR-006, BR-010.

### BP-004: Copy meal
1. User opens a meal of a day and taps copy.
2. User selects target date and target meal.
3. App creates copies of all entries of the source meal in the target (new ids, `updated_at` now).
- **Exceptions:** source meal empty → copy action disabled.
- **Related rules:** BR-004, BR-005, BR-007.

### BP-006: Registration and first launch
1. User chooses email + password, Google or Apple.
2. App shows the goals screen (BR-002); user must save four goals to proceed.
3. App opens the diary.
- **Exceptions:** email already used → error; weak password → error (see FR-001).
- **Related rules:** BR-002, BR-003.

### BP-007: Account deletion
1. User opens Settings → Delete account.
2. App shows confirmation dialog stating deletion is permanent.
3. User re-authenticates (password for email accounts; provider login for Google/Apple).
4. API deletes all user data and the Supabase Auth user.
5. App clears local database and returns to login.
- **Exceptions:** offline → deletion unavailable.
- **Related rules:** BR-017.

## 7. Assumptions & Risks
### Assumptions (stated by user)
| # | Assumption | Validation method |
|---|------------|-------------------|
| A-1 | At least 80% of scanned barcodes are found in Open Food Facts or own/shared products | Not measured in the MVP (no analytics); to be measured after analytics is introduced (section 23) |
| A-2 | Adding a product by barcode takes at most 10 s from opening the app to saved entry | Not measured in the MVP (no analytics); to be measured after analytics is introduced (section 23) |
| A-3 | Friends log entries on at least 5 of 7 days per week | Not measured in the MVP (no analytics); to be measured after analytics is introduced (section 23) |

### Risks
| # | Risk | Impact | Mitigation |
|---|------|--------|------------|
| R-1 | N/A | N/A | No risks were declared by the user for the MVP (the AI cost risk moved to section 23) |

## 8. Success Metrics
| KPI | Target | Timeframe | Measurement |
|-----|--------|-----------|-------------|
| Time from app open to saved entry via scan | ≤ 10 s | Measured per event, evaluated after 30 days of use | Not measured in the MVP; see section 23 |
| Days with at least one entry per week per user | ≥ 5 of 7 | Rolling week, evaluated after 30 days of use | Not measured in the MVP; see section 23 |
| Barcode coverage | ≥ 80% scans with a product found | 30 days of use | Not measured in the MVP; see section 23 |

## 9. Constraints
- **Deadline:** none.
- **Team:** implemented only by an AI coding agent; the author approves.
- **Budget:** no variable costs in the MVP; fixed costs: Apple Developer 99 USD/year, Google Play developer account, Supabase Free (0 USD).
- **Scale:** the author and friends, about 50 users at most.
- **Distribution:** internal testing only (TestFlight, Google Play internal testing). No public store release.
- **Legal:** the app processes email and nutrition diary data; GDPR applies. Account deletion in app (BR-017) is required.
- **Existing systems to reuse:** Open Food Facts data (asked live through the API, D-79), Supabase Auth and Postgres.

# Part II — Product

## 10. Scope
### 10.1 MVP
- Registration and login (email + password, Google, Apple).
- Daily goals (manual).
- Barcode scan, name search, own products (private/shared).
- Diary of the day with the user's own list of meals (five by default), totals of kcal, protein, fat, carbohydrates, remaining vs goals.
- Favorites and recents (20).
- Copy meal.
- Weekly summary (last 7 days, kcal vs goal).
- Offline mode with synchronization.
- Local reminders (up to 3 per day).
- Polish and English UI; light and dark theme by system.
- Account deletion.

### 10.2 Post-MVP
- OCR of nutrition tables on device (Google ML Kit).
- AI meal-photo recognition (see section 23).
- Firebase Analytics with opt-in consent (see section 23).
- Web application for desktop browsers (same Go API and Supabase Auth; platform, framework and feature scope to be defined in a separate PRD before work starts).

### 10.3 Out of Scope
- Premium plan, payments, subscriptions, donations, ads.
- Goal calculator from body data.
- Water, weight, exercise tracking.
- Manual theme switch.
- Server push notifications.
- Admin role and admin panel.
- Public store release.
- Data export.
- Web application and tablet layouts in the MVP (web application is planned post-MVP, see 10.2).

## 11. User Flows

### UF-001: Registration
1. App shows login screen with fields email, password, the link "Forgot your password?", buttons Sign up, Sign in, Google, Apple.
2. User taps Sign up and submits email and password.
2a. App shows the check-email screen: "Check your email to confirm your account. Open the link on this phone." with the button "Back to sign in". The user opens the link from the email on this phone; the app opens through the deep link `io.github.makuchpatryk.leantracker://auth-callback` and signs the user in. Google and Apple sign-in skip this step.
3. App shows goals form (four fields); Save is enabled when all four are valid.
4. App opens the Diary.
- **Forgot password:** the link opens the screen "Reset password" ("Enter your email. We will send a link to set a new password.") with the button "Send link"; after sending it shows "Check your email to reset your password."; the link in the email opens the screen "Set a new password" with the button "Save password"; after saving, the user is signed in and continues as in steps 3–4. "Back to sign in" returns to the login screen.
- **Error states:** invalid email → "Enter a valid email address."; password shorter than 8 characters → "Password must have at least 8 characters."; email taken → "This email is already registered."; no network → "No connection. Try again."; wrong credentials → "Wrong email or password."; email not confirmed → "Confirm your email first. Check your inbox."; Google or Apple failed or cancelled → "Sign-in failed. Try again."; anything else → "Something went wrong. Try again."; the goals could not be loaded → "No connection. Try again." with the button "Try again".
- **Empty states:** N/A.

### UF-002: Diary
1. App shows today's date with arrows to move days and a date picker.
2. App shows summary card: consumed / goal for kcal, protein, fat, carbohydrates, and remaining kcal.
3. App shows one section per meal of the user's list (five by default) with entries, per-meal kcal, and a plus button.
4. User taps an entry to edit quantity, unit, meal, date, or delete it.
- **Error states:** save failure locally → "Could not save entry."
- **Empty states:** meal without entries shows "No entries" and the plus button.
- **M3 scope:** the Diary has date arrows and a date picker (no 5-day strip), the summary card and the meal cards (four fixed meals in M3; the list of meals arrived later, see FR-018). Tapping a meal card opens its details (entries, "Add product"; copy meal arrives in M5). Tapping an entry opens the quantity form, where it can be changed or deleted after a confirmation. Entries are created from a debug-only seed product list until the products module (M4). All of it works offline.

### UF-003: Add entry
1. User taps plus in a meal section; app opens add screen with tabs Search, Favorites, Recents and buttons Scan, Own product.
2. User picks a product by scan, search, favorite or recent.
3. App shows quantity form (quantity, unit, meal, date) with live nutrition preview.
4. User taps Save; app returns to Diary.
- **Error states:** invalid quantity → "Enter a quantity from 0.1 to 10000."
- **Empty states:** Favorites empty → "No favorites yet"; Recents empty → "No recent products".

### UF-004: Own product
1. User taps Own product (or arrives from BR-008).
2. App shows form: name, brand (optional), barcode (optional; read with the camera only, shown as a barcode image with its digits, can be cleared and scanned again), base unit (g/ml), kcal, protein, fat, carbohydrates per 100 base unit, Share with others toggle (off by default), and the switch "Save as a product" (on by default). The form does not ask for a serving size; editing a product keeps the one it has.
3. User saves; with the switch on the product is available for entries, with it off only the values are used for the entry.
4. When the user changes the values of an own product, or deletes it, the entries logged from it become entries typed in by hand (BR-007).
- **Error states:** missing name → "Enter a product name."; value out of range → "Enter a value from 0 to {max}."; barcode already used by the user's own product → "You already have a product with this barcode."

### UF-005: Weekly summary
1. User opens Summary tab.
2. App shows bar chart of 7 days with goal line and average kcal.
- **Empty states:** no entries in 7 days → chart with zero bars and average "—".

### UF-006: Settings
1. Sections: Goals, Meals (list of meals, UF-008), Reminders (up to 3 times), Language follows system (no manual switch), Delete account, Sign out.
- **M2 scope:** the Settings screen has Goals (energy and macros summary, edit button), "Language and theme" ("Follows system settings.") and the button "Sign out". Reminders and Delete account arrive in M7.
- **M7 delivered:** Reminders (up to 3 daily local notifications, times on the phone only) and Delete account (re-authentication, `DELETE /v1/account`, other phones wipe their data on `ACCOUNT_DELETED`). Architecture: AD17.
- **Error states:** adding a fourth reminder is disabled with message "Maximum 3 reminders."

### UF-008: Meals list
1. User opens Settings > Meals; app shows the user's meals in Diary order.
2. User taps rename, edits the name and saves; or taps "Add meal" and enters a name; or drags a meal to change the order.
3. User taps delete on a meal; app asks which meal takes its entries, then deletes it and moves the entries.
- **Error states:** a name that is empty or longer than 40 characters → "Enter a name of 1 to 40 characters."; the list already has 10 meals → "You can have up to 10 meals."; save failure → "Could not save the meals."
- **Empty states:** N/A (the list always has at least one meal; delete is disabled on the last one).

## 12. Functional Requirements

### FR-001: Registration and login
- **Implements:** BP-006, BR-001
- **Description:** The system must support sign-up and sign-in with email + password, Google and Apple through the API and Supabase Auth. The system must require passwords of at least 8 characters. The system must provide password reset by email.
- **Inputs / validation:** email (valid format), password (≥ 8 characters).
- **Edge cases:** Apple sign-in must be offered on iOS and Android; session must persist across app restarts.
- **Acceptance criteria:**
  - Given an unregistered email and a 8-character password, when the user submits sign-up, then an account is created and the check-email screen is shown (there is no consent screen: analytics is future scope, §23).
  - Given a password of 7 characters, when the user submits, then the error "Password must have at least 8 characters." is shown and no account is created.
  - Given a registered user, when the app restarts, then the user stays signed in.

### FR-002: Daily goals
- **Implements:** BR-002, BR-003
- **Description:** The system must store four daily goals per user and allow editing them in Settings.
- **Inputs / validation:** kcal integer 500–10000; protein, fat, carbohydrates integers 0–1000. While a new user types kcal, the macro fields not yet typed are filled with 20% / 30% / 50% of the energy (protein and carbohydrates 4 kcal per g, fat 9), clamped to the range; stored goals being edited are never overwritten.
- **Edge cases:** goals changes apply to all days (no history of goals).
- **Acceptance criteria:**
  - Given kcal = 499, when the user saves, then the error "Enter a value from 500 to 10000." is shown.
  - Given kcal = 2000 typed in the empty form, then protein 100, fat 67 and carbohydrates 250 are suggested.
  - Given valid goals, when the user saves, then the Diary shows the new goals. (The Diary exists from M3; in M2 the saved goals show in Settings → Goals.)

### FR-003: Diary of the day
- **Implements:** BR-004, BR-005, BR-015 (totals), goal
- **Description:** The system must display entries of the selected day grouped by meal of the user's list with per-meal and per-day totals of kcal, protein, fat, carbohydrates, and remaining kcal (`goal - consumed`, negative values displayed with minus sign).
- **Inputs / validation:** date within any past or future day.
- **Edge cases:** day without entries shows zeros.
- **Acceptance criteria:**
  - Given entries of 300 kcal and 200 kcal and a goal of 2000, when the user opens the day, then consumed = 500 and remaining = 1500.

### FR-004: Entry CRUD
- **Implements:** BR-003, BR-005, BR-006, BR-007
- **Description:** The system must create, edit and delete diary entries. Fields: product snapshot, quantity, unit, meal (id from the user's list), entry date.
- **Inputs / validation:** quantity 0.1–10000, one decimal place; unit in {base unit, serving}; meal is an id of 1 to 64 characters; one that is not in the list is shown under the first meal.
- **Edge cases:** editing an entry must not change the product snapshot except quantity, unit, meal and date.
- **Acceptance criteria:**
  - Given a product with 200 kcal per 100 g, when the user saves 150 g, then the entry has 300 kcal.
  - Given a product with serving_size = 30 g and 100 kcal per 100 g, when the user saves 2 servings, then the entry has 60 g and 60 kcal.
  - Given an existing entry, when the product's values change later, then the entry's values remain unchanged.

### FR-005: Barcode scan
- **Implements:** BP-001, BR-008, goal
- **Description:** The system must scan EAN-13, EAN-8, UPC-A and UPC-E barcodes with the device camera and look up the product in this order: own and shared products and Open Food Facts (asked live by the API), completed by the local storage (own products, favorites, recents, the Open Food Facts cache) when the network or Open Food Facts does not answer (D-79).
- **Inputs / validation:** barcode string of 8–13 digits.
- **Edge cases:** camera permission denied; product found in several sources — the order above decides.
- **Acceptance criteria:**
  - Given a barcode present in Open Food Facts, when scanned online, then the product is shown with values per 100 g/ml.
  - Given a barcode absent everywhere, when scanned, then the own-product form opens with the barcode pre-filled.
  - Given no network and a barcode not stored locally or in the Open Food Facts cache, when scanned, then the error `OFFLINE_LOOKUP_UNAVAILABLE` message is shown.
  - Given a barcode of an Open Food Facts product scanned once online, when scanned again without network, then the product is found in the cache.
  - Given Open Food Facts does not answer (the API reports `off_unavailable`), when a barcode is scanned, then own and shared products and the cached product are offered with the notice `productsOffUnavailable`, and no own-product form opens.

### FR-006: Name search
- **Implements:** BP-002, BR-009, BR-014
- **Description:** The system must search by name in local products, own products, shared products and Open Food Facts (asked live by the API for queries of 3 characters or more), and return at most 30 results ordered: favorites, recents, own, shared, Open Food Facts; the cache of Open Food Facts products on the phone completes the results offline and when Open Food Facts does not answer (D-79).
- **Inputs / validation:** query of at least 2 characters.
- **Edge cases:** offline returns the local products and the cached Open Food Facts products; a 2-character query is not sent to Open Food Facts.
- **Acceptance criteria:**
  - Given a favorite product "Skyr", when the user searches "sky", then "Skyr" appears first.
  - Given a private product of another user, when the user searches its name, then it is not returned.

### FR-007: Open Food Facts mapping
- **Implements:** BR-003, BR-006
- **Description:** The API must map Open Food Facts fields to the product model: `product_name` → name, `brands` → brand, `nutriments.energy-kcal_100g`, `proteins_100g`, `fat_100g`, `carbohydrates_100g` → values per 100, `serving_quantity` → serving_size. Base unit must be `ml` when `product_quantity_unit` is `ml` or `l`, otherwise `g`. Products without name or without kcal value are not offered to users: the API drops them (D-79).
- **Edge cases:** missing protein, fat or carbohydrate values map to 0.
- **Acceptance criteria:**
  - Given an Open Food Facts product with `energy-kcal_100g = 52`, when mapped, then `kcal_per_100 = 52`.
  - Given an Open Food Facts product without kcal, when searching, then it is excluded from results.
  - Given an Open Food Facts product with `energy-kcal_100g` 52 is found by the API, when the phone shows it, then its kcal is 52.

### FR-008: Own products
- **Implements:** BR-008, BR-009, BR-003
- **Description:** The system must create, edit and delete own products with the `is_shared` toggle (default off). Editing the name, unit, values per 100 or serving size of a product, or deleting it, turns the entries logged from it into entries typed in by hand (BR-007). An own product can be edited from every tab of the add-entry screen and from the entry form.
- **Inputs / validation:** name 1–120 characters; brand 0–80; barcode 8–13 digits; base unit g or ml; kcal 0–9999; protein, fat, carbohydrates 0–100; serving_size 0.1–10000 optional.
- **Edge cases:** deleting a product must not delete existing entries (BR-007); they stay with their values as entries typed in by hand.
- **Acceptance criteria:**
  - Given a new product, when saved without changing the toggle, then `is_shared = false`.
  - Given a shared product, when the author sets the toggle off, then other users no longer find it.
  - Given a product used in entries, when deleted, then entries remain.
  - Given an entry of an own product, when the user changes that product's kcal per 100, then the entry keeps its old values and is an entry typed in by hand.

### FR-009: Favorites and recents
- **Implements:** BR-010
- **Description:** The system must let the user mark products as favorite and must keep 20 recent unique products.
- **Edge cases:** the 21st recent product removes the oldest.
- **Acceptance criteria:**
  - Given 20 recents, when a new product is used, then the list has 20 items and the oldest is removed.
  - Given a recent product used again, when listed, then it is first.

### FR-010: Copy meal
- **Implements:** BP-004
- **Description:** The system must copy all entries of one meal of a date to another meal and date.
- **Acceptance criteria:**
  - Given 3 entries in breakfast of 2026-01-01, when copied to lunch of 2026-01-02, then 3 new entries exist in that lunch and the sources remain.

### FR-011: Weekly summary
- **Implements:** BR-015
- **Description:** The system must show the 7-day kcal chart, goal line and average.
- **Acceptance criteria:**
  - Given entries on 3 of 7 days with 2000, 1800 and 2200 kcal, when the summary opens, then the average equals 2000 and empty days show 0 bars.

### FR-012: Reminders
- **Implements:** BR-016
- **Description:** The app must schedule up to 3 daily local notifications at user-set times with fixed text "Log your meals" (EN) / "Zapisz swoje posiłki" (PL).
- **Edge cases:** notification permission denied → message with link to system settings.
- **Acceptance criteria:**
  - Given a reminder at 20:00, when the time is reached, then a notification is shown on the device.
  - Given 3 reminders, when the user adds a fourth, then adding is blocked.

### FR-013: Offline and synchronization
- **Implements:** BR-014
- **Description:** The app must store data in a local Drift (SQLite) database and synchronize with the API when network is available. Every syncable record must carry `id` (client-generated UUID), `updated_at` and `deleted_at`. On conflict the latest `updated_at` wins. Deletions must propagate as `deleted_at`.
- **Edge cases:** the same entry edited on two devices — the later `updated_at` wins.
- **Acceptance criteria:**
  - Given offline mode, when the user adds an entry and later gets network, then the entry appears on the server within 30 s.
  - Given two edits of one entry with different `updated_at`, when both sync, then the later one is stored.

### FR-018: Meals list
- **Implements:** BR-005, BR-014
- **Description:** The system must keep a list of meals per user: five defaults on the first start, then add, rename, reorder and delete (UF-008). A default meal without a name of its own shows its translated name (PL, EN); a name the user sets wins and does not change with the language. The list is a synchronized collection `meals` (id, name, position, `updated_at`, `deleted_at`). Deleting a meal sets `deleted_at` and moves its entries to the chosen meal in one transaction; every moved entry gets a new `updated_at` and is synchronized.
- **Inputs / validation:** 1 to 10 meals; name 1 to 40 characters after trimming; the last meal cannot be deleted.
- **Edge cases:** two phones of one account create the defaults at the same time → same ids, last writer wins, no duplicates; a meal deleted on phone A while phone B adds an entry to it → the entry is shown under the first meal of the list.
- **Acceptance criteria:**
  - Given a new user, when the Diary opens, then it shows Breakfast, Second breakfast, Lunch, Afternoon snack, Dinner in this order.
  - Given a meal with 3 entries, when the user deletes it and picks Lunch, then the 3 entries are in Lunch and the meal is gone from the list.
  - Given 10 meals, when the user opens Meals, then adding is disabled.

### FR-016: Account deletion
- **Implements:** BP-007, BR-017
- **Description:** The endpoint `DELETE /v1/account` must delete all user rows and the Supabase Auth user through the Supabase Admin API.
- **Acceptance criteria:**
  - Given a signed-in user who re-authenticated, when deletion is confirmed, then all rows of the user are removed and sign-in with the same credentials fails.

### FR-017: Localization and theme
- **Implements:** goal
- **Description:** The app must provide Polish and English strings selected by system locale (English when the system locale is neither). The app must follow the system light/dark theme.
- **Acceptance criteria:**
  - Given system language Polish, when the app starts, then all UI strings are in Polish.
  - Given system dark mode, when the app starts, then the dark theme is shown.

# Part III — Technical

## 13. Data Model
All tables are in Postgres (hosted on Supabase; the schema needs no Supabase tables or roles, AD19). All timestamps are `timestamptz` in UTC. All `id` values are client-generated UUID v4 unless noted.

### users
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| id | uuid | yes | PK | the auth provider's `sub`; created by the API on the user's first authenticated request |
| created_at | timestamptz | yes | default now() | |
| deleted_at | timestamptz | no | | set when the account is deleted (FR-016); the row stays as a tombstone, so a still-valid token is refused with `ACCOUNT_DELETED` |

### user_settings
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| user_id | uuid | yes | PK, FK users | |
| goal_kcal | int | yes | 500–10000 | |
| goal_protein_g | int | yes | 0–1000 | |
| goal_fat_g | int | yes | 0–1000 | |
| goal_carbs_g | int | yes | 0–1000 | |
| updated_at | timestamptz | yes | | |
| server_seq | bigint | yes | default `nextval('sync_seq')` | pull cursor, raised on every write (D-77) |
- **Relations:** one per user.
- **Retention / deletion:** deleted with the account.

### products
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| id | uuid | yes | PK | |
| owner_id | uuid | no | FK users | set for own products; null for the Open Food Facts rows removed by migration 0009 (D-79) |
| name | text | yes | 1–120 chars | |
| brand | text | no | ≤ 80 chars | |
| barcode | text | no | 8–13 digits; unique per owner | |
| base_unit | text | yes | `g` or `ml` | |
| kcal_per_100 | numeric(6,1) | yes | 0–9999 | |
| protein_per_100 | numeric(5,1) | yes | 0–100 | |
| fat_per_100 | numeric(5,1) | yes | 0–100 | |
| carbs_per_100 | numeric(5,1) | yes | 0–100 | |
| serving_size | numeric(7,1) | no | 0.1–10000 | in base unit |
| is_shared | boolean | yes | default false | |
| updated_at | timestamptz | yes | | |
| deleted_at | timestamptz | no | | |
| source | text | yes | `off` or `own`, default `own` | the API writes only `own` rows since D-79 (the `off` rows of the import were deleted by migration 0009); `source = own` exactly when `owner_id` is set |
| manual_fields | jsonb | yes | array of field names, default `[]` | kept for the previous API version; no code writes it since D-79 |
| server_seq | bigint | yes | default `nextval('sync_seq')` | pull cursor, raised on every write (D-77) |
- **Relations:** many per user.
- **Retention / deletion:** deleted with the account; soft delete through `deleted_at`.
- **Open Food Facts rows:** none are stored since D-79 (migration 0009 deleted them and their unique index). The phone keeps its own cache of Open Food Facts products (`off_products`, Drift schema v6, at most 10 000 per user).

### diary_entries
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| id | uuid | yes | PK | |
| user_id | uuid | yes | FK users | |
| entry_date | date | yes | | local date |
| meal | text | yes | 1 to 64 characters | id of a meal of the user's list (BR-005); a default meal has a fixed id, a custom one a uuid; no foreign key, so an entry of an unknown meal is allowed |
| product_name | text | yes | | snapshot |
| source | text | yes | `off`, `own`, `manual` | |
| source_ref | text | no | | barcode or product id |
| base_unit | text | yes | `g` or `ml` | snapshot |
| kcal_per_100 | numeric(6,1) | yes | | snapshot |
| protein_per_100 | numeric(5,1) | yes | | snapshot |
| fat_per_100 | numeric(5,1) | yes | | snapshot |
| carbs_per_100 | numeric(5,1) | yes | | snapshot |
| quantity | numeric(7,1) | yes | 0.1–10000 | as entered |
| unit | text | yes | base unit or `serving` | |
| serving_size | numeric(7,1) | no | | snapshot, required when unit = serving |
| updated_at | timestamptz | yes | | |
| deleted_at | timestamptz | no | | |
| server_seq | bigint | yes | default `nextval('sync_seq')` | pull cursor, raised on every write (D-77) |
- **Relations:** many per user.
- **Retention / deletion:** deleted with the account.

### favorites
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| id | uuid | yes | PK | |
| user_id | uuid | yes | FK | |
| product_key | text | yes | unique per user (deleted rows too: one row per key, D-77) | `off:{barcode}` or `own:{product_id}` |
| product_snapshot | jsonb | yes | | name, base_unit, values per 100, serving_size |
| updated_at | timestamptz | yes | | |
| deleted_at | timestamptz | no | | |
| server_seq | bigint | yes | default `nextval('sync_seq')` | pull cursor, raised on every write (D-77) |

### recents
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| user_id | uuid | yes | PK part | |
| product_key | text | yes | PK part | same format as favorites |
| product_snapshot | jsonb | yes | | |
| last_quantity | numeric(7,1) | yes | | |
| last_unit | text | yes | | |
| last_used_at | timestamptz | yes | | the API keeps the 20 newest per user |
| updated_at | timestamptz | yes | | |
| server_seq | bigint | yes | default `nextval('sync_seq')` | pull cursor, raised on every write (D-77) |

### meals
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| user_id | uuid | yes | PK part | |
| id | text | yes | PK part, 1 to 64 characters | default meals: `breakfast`, `second_breakfast`, `lunch`, `snack`, `dinner`; custom: uuid |
| name | text | no | 1 to 40 characters | null = a default meal shows its translated name |
| position | integer | yes | 0 to 999 | Diary order |
| updated_at | timestamptz | yes | | |
| deleted_at | timestamptz | no | | |
| server_seq | bigint | yes | default `nextval('sync_seq')` | pull cursor, raised on every write (D-77) |

## 14. Auth & Access Control
- **Method:** Supabase Auth (email + password, Google, Apple). The Flutter app signs in through the Go API (`/v1/auth/*`), which calls Supabase Auth; the app never calls it (AD22). At most 10 password attempts per account and 50 per network address in 15 minutes. The Go API must verify the Supabase JWT (signature through project JWKS, `exp`, `aud`) on every request except the public ones (health and the auth routes a signed-out user calls) and read `user_id` from `sub`.
- **Session:** Supabase access token with refresh token stored in secure storage; the app refreshes it automatically through the API. Only a clear refusal ends the session; without an answer the user stays signed in.
- **Data access:** Go connects to Postgres as the Supabase `postgres` role (D-62). That role bypasses Row Level Security, so isolation rests on every query on user tables filtering by `user_id` from the JWT. Row Level Security must be enabled on all tables with no policies for `anon` and `authenticated` roles, so direct access through Supabase REST is denied.
- **Access matrix:**
| Resource / Action | User (owner) | User (other) |
|-------------------|--------------|--------------|
| Own settings, entries, meals, favorites, recents | read/write | none |
| Own product (private) | read/write | none |
| Own product (shared) | read/write | read |

## 15. Integrations
| Service | Purpose | Data exchanged | Failure handling |
|---------|---------|----------------|------------------|
| Open Food Facts | Product data for barcode lookup and name search | Asked live by the API (Search-a-licious for names, the product API for codes), with an in-memory cache (search 1 h, code 24 h), a global brake (30 searches and 80 codes a minute, 5 min pause after HTTP 429) and a budget per user (15 searches and 30 codes a minute, counted in a shared Redis) (FR-007, D-79, security task 13) | The API answers 200 with `off_unavailable = true` when Open Food Facts fails, times out, is braked or the user's budget is used up; the app never calls Open Food Facts |
| Upstash Redis | Rate limits: sync pushes (20 a minute), the Open Food Facts budget and brake, sign-in attempts; started sign-ins (PKCE) | Account identifier and a counter that expires within a minute; for sign-in a hash of the email, the network address (15 minutes) and the data of a started sign-in (10 minutes) | A push is refused with 503 and the phone retries; Open Food Facts is skipped with `off_unavailable = true`; password sign-in works, sign-up, Google, Apple and reset answer 503 |
| Supabase Auth | Sign-in, tokens, deletion; called by the API only | Credentials, JWT, network address of the user, admin delete | Errors displayed per UF-001 |
| Google and Apple sign-in | Social login | OAuth tokens via Supabase | Error "Sign-in failed. Try again." |

## 16. Platforms & UI
- **Platforms:** Android 10+ and iOS 16+ phones, portrait orientation.
- **Responsiveness:** phone screens from 360 dp width; tablets and landscape are not supported.
- **Languages:** Polish and English, selected by system locale.
- **Accessibility:** scaling with system font size up to 200%; Semantics labels on all interactive elements; text contrast ratio at least 4.5:1.
- **Design reference:** `.ai-flow/docs/design.html` (bundled canvas, open it in a browser): 14 phone boards of 390 × 844 (Logowanie, Cele (pierwsze uruchomienie), Dziennik, Dodaj wpis, Skaner, Ilość, Własny produkt, Szczegóły posiłku, Kopiuj posiłek, Tydzień, Ustawienia, Usuwanie konta; Dziennik and Ilość also in dark). Screen layout, colors (light and dark palettes), the meal accent colors and the Nunito font come from it. Components are Material 3 themed with those tokens; light and dark theme follow the system; no other custom design system. Where the design and §11 differ in a text, §11 wins; where they differ in layout, the design wins.

## 17. Non-Functional Requirements

### NFR-001: Barcode lookup latency
- **Requirement:** From barcode detection to product display, p95 ≤ 4 s online.
- **Verification:** load test of the `/v1/products/barcode/{code}` endpoint and manual timing on a physical device.

### NFR-002: Local operations
- **Requirement:** Saving an entry locally must complete in ≤ 300 ms (p95) on a device with Android 10 or iOS 16.
- **Verification:** Flutter integration test with timing assertion.

### NFR-003: API availability
- **Requirement:** No availability target is defined beyond Cloud Run default behavior; cold start of the Go service must be ≤ 3 s.
- **Verification:** Manual measurement after deploy.

### NFR-004: Security
- **Requirement:** All traffic must use HTTPS. The Supabase service role key and secret key must exist only as Cloud Run environment secrets. The app must not contain any secret or any Supabase key. Every API endpoint except the health check and the public auth routes (sign-up, sign-in, OAuth start, exchange, refresh, reset) must require a valid JWT. Passwords and tokens that pass through the API must not be stored or logged.
- **Verification:** Unit tests for the JWT middleware; repository secret scan in CI.

### NFR-007: Scale
- **Requirement:** The system must support 50 users with up to 200 diary entries per user per month each within Supabase Free limits.
- **Verification:** Manual check of Supabase usage dashboard.

### NFR-008: Business rule tests
- **Requirement:** every business rule BR-xxx implemented in `domain` or `application` has a unit test that does not require network, database or Flutter widgets.
- **Verification:** unit tests run without external services.

## 18. Tech Stack
| Layer | Choice | Version (if fixed) |
|-------|--------|--------------------|
| Frontend | Flutter (Dart), Material 3, `flutter_riverpod` (state), `go_router` (routing), Drift (SQLite), `app_links` and `url_launcher` (sign-in links and pages), `mobile_scanner` (barcode scan) and `app_settings` (opens system settings), local notifications plugin | latest stable at project start |
| Backend | Go REST API on `net/http` (`pgx` for Postgres, `golang-jwt` + `keyfunc` for JWT/JWKS), OpenAPI 3 contract, server generated with `oapi-codegen` (strict std-http), Dart client generated with `swagger_parser` (`dio` + `retrofit`) | latest stable Go at project start |
| Database | Supabase Postgres (Free plan) + Supabase Auth | — |
| Hosting / Deployment | Google Cloud Run (Docker container) for the Go API; TestFlight and Google Play internal testing for the app | — |
| CI/CD | GitHub Actions: tests on every push; manual workflows for API deploy (with migrations) and mobile builds (see 18.2) | — |
| Testing | Unit tests for Go and Flutter (business rules BR-003, BR-006, BR-015, sync conflict resolution) | — |
| Local toolchain | Docker Compose (`supabase/postgres`) for the database; every tool (Go, golangci-lint, Flutter) runs in a pinned Docker image through the root `Makefile`; tool versions are the image variables at its top | — |
- **Repo structure:** single monorepo with strictly separated applications and modules (see 18.1):
  - `/apps/mobile` — Flutter application.
  - `/apps/api` — Go API.
  - `/apps/web` — reserved for the post-MVP web application; must not be created in the MVP.
  - `/apps/api/openapi.yaml` — OpenAPI file, the only contract between applications; owned by the API.
  - `/apps/api/db/migrations` — SQL migrations.
  - `/apps/mobile/openapi.yaml` — committed copy of the contract, checked by `make check-contract`; the Dart client is generated from it.
  - `/docs` — this PRD.
  - `/.github/workflows` — CI/CD.

### 18.1 Architecture
- **Style:** Clean Architecture in both `/apps/mobile` and `/apps/api`. Each application must be split into modules by business capability (`auth`, `settings`, `products`, `diary`, `favorites_recents`, `summary`, `reminders`, `sync`, `account`), and each module must contain the layers `domain`, `application`, `infrastructure`, `presentation` (mobile) or `transport` (API).
- **Dependency rule:** `domain` must not import any other layer, any framework package or any other module's internals. `application` must depend only on `domain` and on interfaces (ports) defined in `domain` or `application`. `infrastructure` and `presentation`/`transport` must depend inward only. Business rules BR-xxx must be implemented in `domain` or `application`.
- **Module boundaries:** a module must communicate with other modules only through its public interface (a single exported API per module: `lib/<module>/<module>.dart` in Flutter, the exported package API in Go; no imports of other modules' `internal` or `src` paths).
- **Application boundaries:** `/apps/mobile`, `/apps/api` and the future `/apps/web` must not import each other's code. They must share only the OpenAPI contract, owned by the API at `/apps/api/openapi.yaml`; each other application keeps a byte-identical copy checked by `make check-contract`. Code shared between applications must not exist outside generated clients.

### 18.2 Deployment & DevOps
Everything in this section is built in M8 (D-61), except the lint and unit-test workflow, which exists from M1 (D-69). Until M8 the system runs locally only.

- **Environments:** exactly one environment, `test`: one Supabase project, one Cloud Run service for `/apps/api`. No production environment exists in the MVP.
- **Pipeline on every push and pull request (GitHub Actions):** lint (`make lint`), Go unit tests, Flutter unit tests (`make test`), repository secret scan (`gitleaks` over the whole history, `make secret-scan`, job `secrets`). A failure must block merging into `main`.
- **API deployment:** a manually triggered GitHub Actions workflow (`workflow_dispatch`) run on `main`. It must execute in this order: (1) run tests, (2) apply SQL migrations from `/apps/api/db/migrations` to the `test` Supabase project, (3) build the Go container image, (4) push the image to a container registry, (5) deploy it to Cloud Run. If any step fails, the workflow must stop and must not execute later steps.
- **Migrations:** forward-only SQL files, numbered in ascending order, applied by the pipeline with a psql runner (`scripts/migrate-remote.sh`) that records applied files in `public.schema_migrations` and skips them on the next run. A migration must not be edited after it has been applied. The Supabase CLI is not used: the `NNNN_*.sql` file names do not match its timestamp format and it cannot be repeated safely on them (M8 deviation, tech plan Q2).
- **Secrets:** stored in GitHub Secrets and injected into Cloud Run as environment variables at deploy time. Required secrets: `DATABASE_URL`, `REDIS_URL` (Upstash, rate limits), `AUTH_PROVIDER`, `AUTH_JWKS_URL`, `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY`, `AUTH_SECRET_KEY` (provider-neutral names, AD19; deploy.md lists them). Secrets must not appear in the repository or in workflow logs.
- **Google Cloud access:** the workflow authenticates with a service account JSON key stored in GitHub Secrets. The service account must have only the roles required to deploy to Cloud Run and push images.
- **Mobile builds:** a manually triggered GitHub Actions workflow that builds the Android app bundle and the iOS archive and uploads them to Google Play internal testing and TestFlight. Signing keys, keystore, passwords and store credentials must be stored in GitHub Secrets.
- **Rollback:** the API must be rolled back by redeploying a previous container image through the same workflow with an image tag input.

## 19. Implementation Plan

### M1: Repo, database and API skeleton
- **Includes:** monorepo setup with the repository structure from 18.1 (a module is created by the milestone that first gives it behavior), SQL migrations for all tables (section 13) applied to a local Postgres, Go service with JWT middleware and health endpoint, OpenAPI file, local run with Docker Compose. M1 works locally only: deployment, hosted migrations and secrets (18.2) are built in M8 (D-61); the lint and unit-test workflow is added in M1 (D-69).
- **Depends on:** —
- **Definition of done:** a request without a valid JWT returns 401; migrations apply to an empty local Postgres; the API runs locally.

### M2: Auth, onboarding, settings
- **Includes:** FR-001, FR-002, FR-017, UF-001, UF-006 (goals, sign out).
- **Depends on:** M1.
- **Definition of done:** a user can sign up through all three methods, set goals and see them after restart; acceptance criteria of FR-001, FR-002 pass.

### M3: Local database, diary and entries
- **Includes:** Drift schema, FR-003, FR-004, UF-002, UF-003 (manual quantity form), BR-004–BR-007 unit tests.
- **Depends on:** M2.
- **Definition of done:** entries can be created, edited, deleted offline; totals match the FR-003 criterion.

### M4: Products, scan, search
- **Includes:** FR-005, FR-006, FR-007, FR-008, UF-004, BP-001, BP-002; API endpoints for products (live Open Food Facts lookup, D-79).
- **Depends on:** M3.
- **Definition of done:** acceptance criteria of FR-005–FR-008 pass on a physical device; NFR-001 measured.

### M5: Favorites, recents, copy meal, weekly summary
- **Includes:** FR-009, FR-010, FR-011, BP-003, BP-004, UF-005.
- **Depends on:** M4.
- **Definition of done:** acceptance criteria of FR-009–FR-011 pass.

### M6: Synchronization
- **Includes:** FR-013, sync endpoints, conflict resolution tests.
- **Depends on:** M5.
- **Definition of done:** acceptance criteria of FR-013 pass with two devices.

### M7: Reminders, account deletion
- **Includes:** FR-012, FR-016, UF-006 (reminders, deletion).
- **Depends on:** M6.
- **Definition of done:** acceptance criteria of FR-012, FR-016 pass.

### M8: Localization, accessibility, distribution
- **Includes:** the rest of 18.2, built last (D-61): the repository secret scan added to the CI pipeline (lint and tests exist since D-69), the manual API deploy workflow with hosted migrations, secrets and Cloud Run deploy, and the manual mobile build and upload workflow; FR-017, accessibility requirements (section 16), TestFlight and Google Play internal testing builds, NFR verification.
- **Depends on:** M7.
- **Definition of done:** CI is green and blocks merging on failure; the API deploys to Cloud Run and migrations apply to an empty Supabase project; the app is installable by friends through internal testing channels; all NFRs verified.

# Appendix

## 20. Decisions Log
| # | Decision | Alternatives considered | Rationale |
|---|----------|-------------------------|-----------|
| D-1 | Scale: the author and friends | Narrow public; wide public | User choice |
| D-2 | No revenue; author pays | Donations; paid AI limits; ads | User choice |
| D-3 | Variable cost budget 50 PLN per month | 200, 500 PLN | User choice |
| D-4 | Supabase Free plan | Pro 25 USD; Free then Pro | User choice (overrides the 25 USD Pro cost in the source brief) |
| D-5 | Internal testing distribution | APK; public stores | User choice |
| D-6 | Android and iOS | — | User choice |
| D-7 | Single role, no admin | User + admin | User choice |
| D-8 | Manual daily goals | Calculator; both | User choice |
| D-9 | Success measured by scan speed (≤ 10 s) and regularity (≥ 5/7 days) | One of the two | User choice |
| D-10 | AI included as demo with 1 per user per day | Out of scope; "coming soon" button | User choice (overrides source brief's AI scope as a full feature) (deferred to post-MVP, see D-59) |
| D-11 | OCR moved to post-MVP | OCR in MVP | User choice |
| D-12 | Superseded by D-78. Fixed meal categories | Single list; custom | User choice |
| D-13 | Day starts 00:00 local | Configurable hour | User choice |
| D-14 | Own products private by default with sharing toggle | Always private; always shared | User choice |
| D-15 | Units g, ml, serving | g only; g and serving | User choice |
| D-16 | Past and future days editable without limit | Only back; only today | User choice |
| D-17 | Free Supabase plan, no deadline, only AI agent implements | — | User choice |
| D-18 | Data collected: email and diary | Body data; anonymous | User choice |
| D-19 | Extra MVP features: weekly summary, offline, copy meal, reminders | — | User choice |
| D-20 | Email + password, Google, Apple | Email only; magic link | User choice |
| D-21 | Polish and English | Polish only | User choice |
| D-22 | Flutter | React Native + TypeScript | User choice |
| D-23 | Supabase + Go REST API (whole API), Go hosted on Cloud Run | Edge Functions; NestJS; Fly.io; Railway | User choice (overrides Edge Functions from the source brief) |
| D-24 | OpenAI GPT-4o mini | Claude Haiku 5.5; Gemini Flash | User choice (deferred to post-MVP, see D-59) |
| D-25 | Go uses Supabase JWT + direct SQL | Supabase REST with RLS | User choice |
| D-26 | Offline conflicts: last write wins | Append-only | User choice |
| D-27 | REST + OpenAPI | gRPC | User choice |
| D-28 | Local notifications | Server push | User choice |
| D-29 | Drift (SQLite) | Isar/Hive | User choice |
| D-30 | GitHub Actions with unit tests | Plus integration tests | User choice |
| D-31 | Barcode lookup p95 ≤ 4 s | ≤ 2 s | User choice |
| D-32 | Light/dark by system | Light only; manual | User choice |
| D-33 | Account deletion in app | Via admin | User choice |
| D-34 | AI returns ingredients with weights, editable | Single entry; DB matching | User choice (deferred to post-MVP, see D-59) |
| D-35 | Up to 3 reminders per day | One; per meal | User choice |
| D-36 | Weekly summary: kcal vs goal, last 7 days | Calendar week; with macros | User choice |
| D-37 | Recents: 20 | 50 | User choice |
| D-38 | Monorepo | Two repos | User choice |
| D-39 | Product name Lean Tracker | — | User input |
| D-40 | Markdown, English PRD | — | User choice |
| D-41 | Password minimum 8 characters | 12 | User choice |
| D-42 | Favorites available offline | Online only | User choice |
| D-43 | Firebase Analytics with opt-in | Own events table; opt-out | User choice (deferred to post-MVP, see D-59) |
| D-44 | Android 10+, iOS 16+ | Android 8+, iOS 15+ | User choice |
| D-45 | Global AI block at 1000 calls per month, counted by calls | Token-based estimate | User choice (deferred to post-MVP, see D-59) |
| D-46 | Basic accessibility | None | User choice |
| D-47 | Validation ranges: quantity 0.1–10000, kcal goal 500–10000 | Narrower ranges | User choice |
| D-48 | AI limit day and month in Europe/Warsaw | UTC; device time zone | User choice (deferred to post-MVP, see D-59) |
| D-49 | Superseded by D-76. Open Food Facts is not stored server-side; products are copied into entry snapshots | Server cache | Implementation detail derived from D-26 and offline requirement; not confirmed separately |
| D-50 | Future desktop application is a web application (browser), planned post-MVP; the user declined changes to the AI model and distribution for now | Native desktop (Windows/macOS/Linux) | User choice |
| D-51 | Monorepo with Clean Architecture, module-per-capability, strict application and module boundaries | Layered without strict boundaries | User requirement; the concrete layer names, module list and directory names are derived from it and not confirmed separately |
| D-52 | One environment (`test`); no production in the MVP | Test + production | User choice |
| D-53 | API deploy is a manual GitHub Actions workflow | Automatic on merge to main | User choice |
| D-54 | Migrations are applied in the pipeline before the API deploy | Manual Supabase CLI | User choice |
| D-55 | Secrets in GitHub Secrets, injected as Cloud Run environment variables | GCP Secret Manager | User choice |
| D-56 | GitHub Actions authenticates to Google Cloud with a service account key | Workload Identity Federation | User choice |
| D-57 | Mobile builds and uploads through a GitHub Actions workflow | Manual local builds | User choice |
| D-58 | Container registry, rollback by image tag, forward-only migrations and the secret names in 18.2 | Other registries | Derived from D-53–D-57; not confirmed separately |
| D-59 | AI meal-photo recognition and Firebase Analytics are removed from the MVP and recorded as future scope (section 23) | Keep in MVP | User choice; decisions D-10, D-24, D-34, D-43, D-45, D-48 and the KPI measurement method are deferred with them |
| D-60 | UI follows `.ai-flow/docs/design.html` (14 boards, light and dark palettes, Nunito) on top of Material 3 components | Plain Material 3 with a seed color | User choice; the design file was added after PRD v1.0. Bundling the Nunito font as an app asset and mapping the tokens to the Flutter `ColorScheme` are derived, not confirmed separately |
| D-61 | CI, deployment, hosted migrations and secrets (18.2) are built last, in M8; M1–M7 run and are tested locally only | CI and deploy in M1 | User choice; everything works locally first, so nothing earlier needs the pipeline |
| D-62 | The Go API connects to Postgres as the Supabase `postgres` role; isolation relies on every query filtering by `user_id` from the JWT (BR-001) | Dedicated database role | User choice for simplicity; bends the dedicated-role wording of §14. RLS still blocks Supabase REST |
| D-63 | Flutter state with `flutter_riverpod` (providers declared in `app/`), routing with `go_router` | Provider, Bloc; Navigator 2 by hand | User choice |
| D-64 | Go server generated with `oapi-codegen` (strict server on std `net/http`) into `apps/api/internal/gen/openapi`; Dart client generated with `swagger_parser` into `lib/gen/`; generated code is committed and never edited | openapi-generator; hand-written handlers or chi | User choice; the generated Go package sits outside `platform/` so module `transport` layers can implement it |
| D-65 | JWT verified with `golang-jwt` v5 and `keyfunc` v3 against the project JWKS; only ES256 and RS256 accepted; JWKS fetched lazily so the API starts without an Auth server | Fail fast on JWKS errors; HS256 shared secret | User choice; legacy HS256-only projects are rejected by design |
| D-66 | Tools run in pinned Docker images through the root `Makefile`; local stack is `docker compose` with Postgres only (`supabase/postgres`, no local Auth); migrations are verified by applying them (`make db-reset`) | Host-installed toolchain; Supabase CLI stack; goose or golang-migrate | User choice |
| D-67 | Error body is flat `{code, message}` with a closed `ErrorCode` list in the contract; `GET /v1/health` returns `Health` `{status: ok\|unavailable}` (200 or 503) | Nested `{error:{...}}`; shared Error body for 503 | User choice |
| D-68 | No empty module skeletons in M1; "unique per owner" for product barcode and for favorites applies to live rows only (partial unique indexes where `deleted_at is null`) | Skeletons for all nine modules; plain unique constraints | User choice for skeletons and the barcode index; the same rule for favorites is derived, not confirmed separately. A deleted product's barcode and a removed favorite can be reused |
| D-69 | A GitHub Actions workflow runs `make lint` and `make test` on every push to `main` and every pull request, from M1; deploy, hosted migrations, secrets and the secret scan stay in M8 | Wait for M8 | User choice; amends D-61 |
| D-70 | The OpenAPI contract is owned by the API at `apps/api/openapi.yaml`; the mobile app keeps a committed copy at `apps/mobile/openapi.yaml` that `make check-contract` (its own command and CI job) keeps byte-identical; the database schema lives in `apps/api/db/` (`migrations/`, `local/`). Supersedes the root `contracts/openapi` and `db/` locations | Root `contracts/` and `db/` shared by all applications; mobile reading the API's file directly; symlink | User choice: each application owns what it uses and never reaches into another's folder |
| D-71 | Local Supabase Auth: GoTrue (`supabase/auth`) on the compose database, behind an nginx gateway that serves the hosted `/auth/v1` paths, with Mailpit catching the emails; started by `make up`. The ES256 dev signing key is generated by `make auth-keys` into the git-ignored `.cache/`. Amends D-66 (the local stack is no longer Postgres only) | Hosted Auth with a seed helper; hosted database (bends D-61); Supabase CLI stack (needs a host install, against D-66) | User choice: the email flows run without a hosted project and offline |
| D-72 | Email confirmation is on, with a check-email screen; password reset ships in M2; the deep link is `io.github.makuchpatryk.leantracker://auth-callback`; Google and Apple sign-in use Supabase OAuth in the browser (no native SDKs); the auth flow is PKCE | Confirmation off; reset later; native `google_sign_in` and `sign_in_with_apple` (two more packages, more platform config) | User choice; fewer packages and one code path |
| D-73 | Superseded by D-77. In M2 the goals are stored only through the API (`GET` and `PUT /v1/settings`, one `Settings` schema without `updated_at`); there is no local cache until Drift arrives in M3; the error codes `VALIDATION_ERROR`, `SETTINGS_NOT_FOUND` and `INTERNAL_ERROR` are generic and reused by later routes | Local cache now (throwaway before Drift); route-specific codes; separate input and output schemas | User choice |
| D-74 | The session is kept with `flutter_secure_storage` (PRD §14), `yaml` is a dev dependency for the AD6 limits test, and `API_BASE_URL` is a non-secret `--dart-define` next to `SUPABASE_URL` and `SUPABASE_ANON_KEY` | The `supabase_flutter` default (SharedPreferences) | Owner-approved 2026-11-27; §14 requires secure storage |
| D-75 | Superseded by D-77 for the goals (they are edited offline and synced). M3 local data choices: the goals are cached in Drift per user and read when the API is unreachable, while goal edits stay online-only until sync (M6); one device database with `user_id` on every row and one repository per user scope; numbers stored as REAL; entries come from debug-only seed products behind a `ProductSource` port until M4; delete is a soft delete (`deleted_at`) after a confirmation dialog; `drift_flutter` is added to open the database (not in §18); the Diary has no 5-day strip and the quantity form no quick-amount chips | Goals through the API only (breaks BR-014); one database file per user; integer tenths for numbers; a manual product form in M3; a hard delete; `drift` with `path_provider` | User choice; owner-approved `drift_flutter` 2026-11-27 |
| D-76 | Superseded by D-79 for the Open Food Facts import (the rest of the row still holds: own products, favorites, recents and the sync of them). M4 products: Open Food Facts is imported into our Postgres `products` table by `apps/api/cmd/offsync` (JSONL dump, run by hand), in one table with `source` (`off`/`own`) and `manual_fields`, OFF rows have `owner_id` null; a product without name or kcal is stored hidden, listed by `offsync --report` and completed with `offsync --fix`, which protects the field from later imports; a product gone from OFF is soft-deleted; search is one SQL statement ordered own, shared, OFF with a `pg_trgm` index and a statement timeout; the device stores only own products, favorites and recents (Drift schema v2); the full OFF import may exceed the 500 MB Supabase Free limit (D-3, D-4), accepted by the owner and measured before the first hosted import; `mobile_scanner` scans and `app_settings` opens the system settings when the camera is denied; the ODbL attribution is in Settings > About | Live Open Food Facts API (D-49); a separate OFF table; a system user for OFF rows; a scheduled sync; no settings link | Owner choice in M4 planning; `app_settings` approved 2026-12-08 |
| D-77 | M6 sync: the phone stays local-first and syncs through one generic protocol, `POST /v1/sync/push` (per-record result), `GET /v1/sync/pull?cursor=` (pages of 500 by `server_seq`) and `GET /v1/sync/entries` (older diary history by date range); a record carries `updated_at`, the later one wins as a whole record (recents by `last_used_at`), a time later than the server clock is clamped to now, a tie keeps the server row; a favorite is identified by `(user_id, product_key)`, the server keeps the 20 newest recents; goals live in Drift and travel as one more collection, so `GET`/`PUT /v1/settings` and `POST`/`PUT`/`DELETE /v1/products` are removed (own products are written through sync only); a new device first pulls the last 7 days and backfills older history in the background; manual sign-out syncs, warns about unsent changes and deletes the local data; dates in the contract are `yyyy-MM-dd` strings | Per-resource endpoints; keeping the goals API next to sync; time-of-arrival or field-level merge; a 7-day window after the update | User choice |
| D-78 | Custom meals (task 07): the user's meals are a list of 1 to 10 with five defaults (Breakfast, Second breakfast, Lunch, Afternoon snack, Dinner), editable (add, rename, reorder, delete); an entry holds the meal id; the list is the synchronized collection `meals`; deleting a meal moves its entries to a chosen meal; reverses BR-005 and D-12 | Fixed four categories; an enum of meals; an id by position | User choice |
| D-79 | Open Food Facts is asked live and not stored on the server: the API's `products` module proxies search and barcode lookup, reads own and shared products from Postgres and asks Open Food Facts at the same time (Search-a-licious for names from 3 characters, the product API for codes); the answer is 200 with `off_unavailable = true` when Open Food Facts does not answer, and the phone is told with a notice; the API caches (search 1 h, code 24 h, 2000 entries) and brakes (8 searches and 80 codes a minute, 5 min after HTTP 429) in memory, so the API runs on one Cloud Run instance; the phone keeps a cache of the Open Food Facts products the API returned (`off_products`, at most 10 000 per user, the oldest go first except logged products and live favorites and recents), used offline and when Open Food Facts does not answer, not synced and wiped with the local data; migration 0009 deletes the stored OFF rows and `cmd/offsync` is removed; the User-Agent names the app and the optional `OFF_CONTACT` | The import of D-76 (its size against the 500 MB limit), the phone calling Open Food Facts directly (per-user limits, privacy policy change, AD13 of the earlier design) | Owner decision for the live lookup; the limits and the cache size are the values of the adapters and the phone, to be observed |

## 21. Open Questions
None.

## 22. Glossary
| Term | Definition |
|------|------------|
| kcal | Kilocalories, energy unit |
| Macros | Protein, fat and carbohydrates in grams |
| OFF | Open Food Facts, open product database with barcode lookup |
| Entry | One diary record of a product with quantity, unit, meal and date |
| Meal | One item of the user's list of meals (Breakfast, Lunch, or a custom one); entries belong to a meal by its id |
| Snapshot | Copy of product name and values stored in an entry |
| Serving | Unit defined by a product's `serving_size` |
| OCR | Text recognition of nutrition tables (post-MVP) |

## 23. Future Scope (post-MVP, not implemented in the MVP)
This section keeps the specification of features deferred by the user. Nothing in it must be built in the MVP. Identifiers are kept so that the specification can be restored without renumbering. When these features return, the architecture must follow 18.1 (module `ai` and module `analytics`), the secrets `OPENAI_API_KEY`, `AI_DAILY_LIMIT_PER_USER`, `AI_MONTHLY_LIMIT_GLOBAL` must be added to 18.2, the model `ai_usage` must be added to section 13, and the API route `POST /v1/ai/recognize` must be added to the OpenAPI contract.

### 23.1 AI meal-photo recognition (demo)
- **Context:** OpenAI GPT-4o mini (vision) called from the Go API; budget cap 50 PLN per month; Europe/Warsaw day and month boundaries; the add-entry screen gets an AI button; source value `ai` is added to `diary_entries.source`.
- **Integration:** OpenAI API (GPT-4o mini, vision): JPEG ≤ 1 MB → ingredient list; timeout 20 s → `AI_PROVIDER_ERROR`; no limit consumed.
- **Access:** AI recognition 1/day per user, subject to the global limit.
- **KPI:** AI monthly cost ≤ 50 PLN each calendar month, measured on the OpenAI usage dashboard and enforced by BR-011.
- **Risk R-AI-1:** AI cost exceeds 50 PLN per month; mitigation: BR-011 (1 per user per day, global monthly limit 1000 with automatic block) and BR-013 (photo resize).

### BR-011: AI demo limits
- **Rule:** The system must allow at most 1 successful AI recognition per user per calendar day in time zone Europe/Warsaw. The system must allow at most 1000 AI recognitions per calendar month in time zone Europe/Warsaw across all users. After the monthly limit is reached, the system must reject all AI requests until the first day of the next month with error `AI_MONTHLY_LIMIT`. Failed calls (provider error, invalid image) must not consume the user's daily limit. The limits must be configurable through environment variables `AI_DAILY_LIMIT_PER_USER` (default 1) and `AI_MONTHLY_LIMIT_GLOBAL` (default 1000).
- **Applies to:** AI recognition.
- **Exceptions:** None.

### BR-012: AI result is a proposal
- **Rule:** The system must return AI results as an editable proposal: a list of ingredients, each with name, estimated weight in grams and kcal, protein, fat, carbohydrates per 100 g. The system must save diary entries only after the user confirms the proposal. The user must be able to edit name, weight and values and remove ingredients before confirming.
- **Applies to:** AI recognition.
- **Exceptions:** None.

### BR-013: Photo handling
- **Rule:** The app must resize the photo to a maximum of 1024 px on the longer side and encode it as JPEG before sending it to the API. The system must not store the photo after the recognition request finishes.
- **Applies to:** AI recognition.
- **Exceptions:** None.


### BP-005: AI meal recognition (demo)
1. User taps AI button and takes or selects a photo.
2. App resizes the photo (BR-013) and sends it to the API.
3. API checks daily and monthly limits (BR-011).
4. API calls OpenAI GPT-4o mini and returns a proposal.
5. User edits and confirms (BR-012); app saves entries.
- **Statuses & allowed transitions:** request status `success` or `failed`; a request counts toward the limits only in `success`.
- **Exceptions:** daily limit reached → `AI_DAILY_LIMIT`; monthly limit reached → `AI_MONTHLY_LIMIT`; provider error → `AI_PROVIDER_ERROR`; offline → button disabled with message.
- **Related rules:** BR-011, BR-012, BR-013.


### UF-007: AI recognition
1. User taps AI; app opens camera/gallery picker.
2. App shows loading state, then proposal list with editable name, weight, values per 100 g.
3. User taps Confirm, chooses a meal and date; app saves entries.
- **Error states:** daily limit → "Daily AI limit reached. Try again tomorrow."; monthly limit → "AI is unavailable until next month."; provider error → "Recognition failed. Try again."; offline → button disabled.
- **Empty states:** AI returns no ingredients → "No food recognized."

### FR-014: AI recognition (demo)
- **Implements:** BP-005, BR-011, BR-012, BR-013, R-1
- **Description:** The API endpoint `POST /v1/ai/recognize` must accept a JPEG image up to 1 MB, check limits, call OpenAI GPT-4o mini and return a JSON list of ingredients (name, weight_g, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100). The OpenAI API key must exist only in the Go service environment.
- **Inputs / validation:** `Content-Type: image/jpeg`, size ≤ 1 MB.
- **Edge cases:** provider timeout after 20 s returns `AI_PROVIDER_ERROR` and does not consume the limit.
- **Acceptance criteria:**
  - Given a user with 0 recognitions today, when a valid photo is sent, then HTTP 200 returns a proposal and the daily counter becomes 1.
  - Given a user with 1 recognition today (Europe/Warsaw), when another request is sent, then HTTP 429 with `AI_DAILY_LIMIT` is returned.
  - Given 1000 recognitions in the month, when any user sends a request, then HTTP 429 with `AI_MONTHLY_LIMIT` is returned.
  - Given provider failure, when the request ends, then the counters are unchanged.

### FR-015: Analytics
- **Implements:** BR-018, A-1, A-2, A-3
- **Description:** The app must log Firebase Analytics events only after consent: `entry_saved` (source: scan|search|favorite|recent|ai|copy), `entry_saved_via_scan` (duration_ms from app open), `barcode_scan`, `barcode_not_found`, `ai_recognition` (status).
- **Acceptance criteria:**
  - Given consent declined, when the user saves an entry, then no event is sent.
  - Given consent accepted, when the user saves an entry from a scan, then `entry_saved_via_scan` is sent with `duration_ms`.

### ai_usage
| Field | Type | Required | Constraints | Notes |
|-------|------|----------|-------------|-------|
| id | uuid | yes | PK, server-generated | |
| user_id | uuid | yes | FK | |
| used_at | timestamptz | yes | | |
| day_warsaw | date | yes | | date in Europe/Warsaw |
| month_warsaw | text | yes | `YYYY-MM` | |
- **Relations:** only `success` calls are stored.
- **Retention / deletion:** deleted with the account; rows older than 13 months must be deleted by a scheduled job.


### 23.2 Firebase Analytics (opt-in)
- **Context:** Firebase Analytics SDK in the Flutter app; opt-in consent screen on first launch; consent toggle in Settings; used to measure assumptions A-1, A-2, A-3 and the KPIs in section 8 (events `barcode_scan`, `barcode_not_found`, `entry_saved`, `entry_saved_via_scan`).
- **Integration:** Firebase Analytics, events from FR-015, silent failure.
- **Privacy:** the app must not send data to Firebase before consent.
- **Verification:** a test that analytics are disabled before consent.

### BR-018: Analytics consent
- **Rule:** The app must not send any data to Firebase Analytics before the user gives opt-in consent on first launch. The user must be able to change consent in settings at any time. Analytics events must not contain email, product names or entry contents.
- **Applies to:** App.
- **Exceptions:** None.


### NFR-005 and NFR-006 (deferred)
### NFR-005: Privacy
- **Requirement:** The app must not send data to Firebase before consent. Photos must not be persisted on the server.
- **Verification:** Test that analytics are disabled before consent; code review of the AI handler.

### NFR-006: Cost
- **Requirement:** OpenAI cost must not exceed 50 PLN per calendar month; enforced by BR-011.
- **Verification:** Unit test of limit logic; monthly review of the OpenAI dashboard.


### M-AI (deferred): AI demo
- **Includes:** FR-014, UF-007, BP-005, limits and `ai_usage`.
- **Depends on:** M6.
- **Definition of done:** acceptance criteria of FR-014 pass, including daily and monthly limit tests.

