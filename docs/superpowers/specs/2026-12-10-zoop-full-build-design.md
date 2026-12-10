# Zoop by Club 1964: full build (audit and rework)

Date: 2026-12-10. Owner request, 10 Dec: audit everything asked so far, bring in the
features shown in the 9 Dec mockups (WHOOP + Hume + Apple Watch), professional
icons everywhere, Apple Health two-way, automatic tracking, fix band disconnects
and inaccurate numbers, then build IPA + APK.

## Why

The 9 Dec build kept most of the OpenStrap screens as they were and only added a few
cards. The owner saw mockups with Health Score, Apple-style rings, body index and
more, and none of that is in the app. The app must look and work like the mockups.

## Audit (10 Dec) — promised vs in the app

| Feature (mockup / request) | Before this build |
|---|---|
| Sleep / Recovery / Strain dials | Present (order Recovery/Strain/Sleep) |
| Activity rings Move / Exercise / Stand | Partial: Steps / Strain / Move(500 fixed) |
| Stress card on Today | Missing (only a row on Health) |
| Health Score + Healthspan trend | Missing |
| Today's activities list | Hidden behind "Breakdown of your day" |
| Tonight card (bedtime, alarm) | Partial |
| Weekly AI report | Missing |
| Sleep score 0-100 | Missing (upstream refused it) |
| Body index: weight, BMI, body fat, lean mass | Weight hidden; rest missing |
| Apple Health read of sleep, HR, HRV, steps, energy, SpO2, resp, body | Not read |
| Apple Health write | Exists, OFF by default |
| Band page: serial, last sync, data waiting, battery history, sync history | Missing |
| Low heart-rate alert | Missing (high exists, hidden) |
| Coach quick actions incl. "Plan my workout", "Explain this" | Partial |
| Icons on every metric row | ~17 places without (see audit list) |

## Build, in order

Each phase ships through CI (analyze + 6 test shards) before the next.

### Phase 1 — Today and icons
- One icon set for every metric, `lib/ui2/metric_icons.dart`: metric key → (icon,
  colour). Used by Health monitor rows, rings legend, Sleep "Against your usual"
  rows, Health Trends cards, absence cards, Coach starters.
- Activity rings, Apple order and colours: Move (active kcal vs goal, red), Exercise
  (active minutes vs 30, green), Stand (hours with movement vs 12, blue). Exercise =
  the existing `active_min` metric. Stand = hours of the day with ≥ 1 minute of
  stepping from the band's step spans (phone steps as fallback).
- Health Score card (0-100) with Healthspan 30-day trend lines (HRV, resting HR,
  sleep regularity, active minutes). Score = mean of per-metric 0-100 positions
  against the user's own usual range; shown only with ≥ 7 days of data; each part
  listed so it is never a black box.
- Stress card: last night's stress with level and 7-day bars, Breathe button.
- Today's activities: sleep, naps and workouts of the day as rows with icons.
- Tonight card after 17:00: bedtime target, sleep need, alarm.

### Phase 2 — Apple Health two-way and Body
- One "Connect Apple Health" (Profile › Your band) asks read AND write, turns
  export on, and runs import. First-run prompt on Today until connected.
- Read: sleep analysis, heart rate, HRV, resting HR, steps, active energy, SpO2,
  respiratory rate, weight, BMI, body fat, lean mass. Stored with the source app.
- Shown: Body card (weight, BMI, body fat, lean mass, trend) on Health; a
  "From Apple Health" day panel on Health with the day's values and source;
  Apple sleep shown on the Sleep tab for nights the band has none, labelled.
- Band data keeps feeding scores; Apple data fills gaps and is labelled, never
  silently mixed into band-derived scores.

### Phase 3 — Band
- Band page: serial, last sync time, records waiting, battery history chart (from
  stored samples), sync history list (from the sync log).
- Disconnect: visible "Reconnecting…" state with a tap-to-reconnect; shorter
  supervisor interval in foreground; log every drop with reason so the owner's
  shared log shows why.
- Low heart-rate alert beside the high one, both in Band settings.

### Phase 4 — Sleep score, AI
- Sleep score 0-100: duration vs need (50), efficiency (25), regularity (25), with
  the parts listed.
- Weekly AI report (Sunday) card + screen; offline summary when no AI key.
- Coach: quick actions always visible (Plan my workout, Explain my recovery,
  Bedtime tonight, Log a meal); "Explain" on Recovery/Sleep/Strain details opens
  the coach with the question.

### Phase 5 — Release
- All tests green, IPA + APK uploaded to `club1964-latest`.

## Not possible / needs the owner
- Data accuracy: needs the screens or numbers that look wrong (screenshot next to
  the WHOOP app or Apple Health) to find the cause.
- Disconnect root cause: needs the sync log (Profile › Report issue › Share log)
  from a day it happened.
- Medical-grade features (AFib, SpO2 dip index) stay out.
