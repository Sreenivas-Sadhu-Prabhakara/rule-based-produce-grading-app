# Rule-based produce grading app

Offline Android and iOS app for collection-centre graders: measure a sample
(unit sizes, moisture readings, defect count, photo), apply the published grade
rules as numbers, and get a grade, a price band and a tamper-evident evidence
record for the lot. Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/)
— open-source software for micro and small businesses in India and the Philippines.

Explainer and worked example: https://sreenivas-sadhu-prabhakara.github.io/rule-based-produce-grading-app/

## What it does

- **Standards.** A commodity's grades, best first. Each grade may test minimum
  unit size (with an undersize tolerance), maximum average moisture and maximum
  share of defective units, and carries a price band per kg. The app refuses a
  standard whose lower grade is stricter than the one above it, or that can be
  paid more. Editing a standard bumps its revision.
- **Grading.** Enter the sample; the app tries the grades best first and awards
  the first whose every test passes. Each test is shown in words (required vs
  found). A sample missing a needed measurement, or smaller than the standard's
  minimum, is *Incomplete* — never graded. Failing every grade is *Below grade*.
- **Price band.** Per-kg band of the awarded grade and the lot value range
  (net weight × price, rounded half-up to the paisa/centavo).
- **Evidence record.** Each assessment stores a full copy of the rules used,
  the measurements, every test, the price band, the photo's SHA-256 and a
  SHA-256 over the whole record (canonical JSON). The lot screen re-checks the
  fingerprint *and* re-runs the grade against the stored measurements.
- **Disputes.** "Dispute: re-grade" takes a fresh sample and a required reason
  and adds a new assessment; the original stays in the history.
- **Exports.** Grading slip (plain text, to copy and hand over) and the full
  register as CSV, one row per assessment, formula-injection safe.

All arithmetic is integer: sizes in mm, moisture and percentages in tenths of a
percent, weight in grams, money in paise/centavos. A value exactly on a limit
passes it ("not more than").

## Who it's for

Graders and procurement staff at FPO collection centres, cooperative buying
points and aggregators in India, and buying/trading stations in the
Philippines, who grade by hand and pay by grade.

## The named rules it implements

| Market | Named framework | What the app takes from it | What you must enter |
|---|---|---|---|
| India | AGMARK — Agricultural Produce (Grading and Marking) Act, 1937, and the commodity-specific Grading and Marking Rules | Grade designations (Grade I / II / III) in the India template; the structure "grade = set of maximum/minimum limits" | Every limit and price for your commodity — template values are placeholders, **check current rules** |
| Philippines | Philippine National Standards (PNS/BAFS) for agricultural produce, Department of Agriculture | Class names (Extra Class / Class I / Class II) in the Philippines template | Every limit and price for your commodity — template values are placeholders, **check current rules** |

The app does not ship any official threshold. It evaluates whatever limits you
enter, exactly, and prints the standard's source line on every slip.

## Install and run

Flutter 3.44+ (Dart 3.12).

```sh
flutter pub get
flutter run                  # phone or emulator
flutter test                 # 50 tests: fixed-point parsing, standard checks,
                             # grade engine, evidence seals, register, export,
                             # domain purity, full app flow
flutter analyze
flutter build apk --release
flutter build ios --release
```

Layout: `lib/domain/` pure Dart (grading engine, standards, evidence, export —
no Flutter imports, enforced by a test), `lib/data/` storage, `lib/ui/`
screens, `docs/` the Pages explainer.

Dependencies, each doing something the app cannot do itself: `crypto`
(SHA-256), `image_picker` (sample photo), `shared_preferences` (on-device
storage).

## Scope and accuracy (what it does NOT do)

- **No official thresholds.** Templates hold placeholder numbers, labelled as
  such. Enter the published figures for your commodity. Not affiliated with or
  certified by AGMARK/DMI, DA or BAFS; an app grade is not an official grading
  certificate.
- **Three measures only:** size (with tolerance), average moisture, defect
  share. Colour, maturity, variety purity, foreign matter, odour, per-defect-type
  limits and maximum size are not modelled — count them as defective units or
  note them. (Judgement call: one defect total per standard keeps entry fast at
  the table; per-type limits are the natural next extension.)
- **No measurement or image analysis.** Sizes come from your gauge, moisture
  from your meter; the photo is evidence, hashed, not analysed.
- **Units inspected** defaults to the number of sizes entered when left blank.
- **One phone, no sync, no backup.** Export the CSV. Photos are downscaled
  (max 1280 px) and stored in app key-value storage — fine for hundreds of
  lots, not tens of thousands.
- **The fingerprint detects edits, it does not prevent them**: anyone with the
  phone can delete a lot. Hand the farmer the slip (with its record hash) at
  the table if the record must be checkable later.
- No network calls. (Only the Android/iOS apps are supported; a Flutter web
  build, used here only for a local browser check, fetches fonts from Google's
  CDN at runtime and is not shipped.)

## License

MIT — see [LICENSE](LICENSE).
