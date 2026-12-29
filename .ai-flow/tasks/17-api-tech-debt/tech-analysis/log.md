| Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- |
| 2026-12-29 13:56 | tech-analysis | parametr | .ai-flow/tasks/17-api-tech-debt/biz-analysis/analysis.md |
| 2026-12-29 13:56 | tech-analysis | depth: deep | |
| 2026-12-29 13:59 | tech-analysis | repo scan done, summary confirmed | |
| 2026-12-29 14:00 | tech-analysis | Q1: gdzie ma leżeć PKCE code verifier przy logowaniu Google/Apple i resecie hasła, skoro logowanie idzie przez API? | API trzyma verifier w Redis |
| 2026-12-29 14:01 | tech-analysis | Q2: sprzeciw: verifier w Redis łamie Q10 (logowanie social przy padniętym Upstash); alternatywa: telefon trzyma verifier | Zostaje Redis (keep as is) |
| 2026-12-29 14:02 | tech-analysis | Q3: czy aplikacja mobilna ma dalej używać pakietu supabase_flutter? | Usuń supabase_flutter (Recommended) |
| 2026-12-29 14:03 | tech-analysis | Q4: Supabase /token liczy limit per IP (150/5 min, wspólny); bez przekazania IP cały ruch z API to jeden kubełek. Co robimy? | Sekretny klucz + Sb-Forwarded-For (Recommended) |
| 2026-12-29 14:04 | tech-analysis | Q5: 401 zatrzymuje silnik sync; offline po wygaśnięciu tokenu wylogowuje (sprzeczne z Q8). Jak ma być? | Brak tokenu = ponowienie (Recommended) |
| 2026-12-29 14:05 | tech-analysis | Q6: liczby limitu logowania hasłem w oknie 15 min (analysis Q9 bez liczb) | 10 na konto, 50 na IP (Recommended) |
| 2026-12-29 14:06 | tech-analysis | Q7: test przeciwko prawdziwemu GoTrue z make up poza testami jednostkowymi i httptest? | Unit + httptest (Recommended) |
| 2026-12-29 14:08 | tech-analysis | write the plan? | Write the plan (Recommended) |
| 2026-12-29 14:08 | tech-analysis | second model run: skipped | |
| 2026-12-29 14:09 | tech-analysis | plan saved | .ai-flow/tasks/17-api-tech-debt/tech-analysis/plan.md |
