# Phase 1 Manual Validation Procedures — M-01/P-01 and M-03/P-05

- Status: **PROCEDURE PREPARED — NOT EXECUTED**
- Date: 2026-12-27
- Scope: D-P1-03 required evidence before corresponding loader/UI and storage/sync implementation sign-offs.
- Evidence baseline: Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9` only. macOS and Windows SketchUp 2024/2025/2026 remain **UNVERIFIED**. Do not use this procedure to claim compatibility with untested platforms.

## 1. M-01 / P-01 — Loader/UI Evidence Procedure

### Current implementation coverage

- Implemented: extension registration file `electropro.rb`, loader/bootstrap in `lib/electropro/bootstrap.rb` and `lib/electropro/main.rb`, menu/toolbar command, and static HtmlDialog UI skeleton (`ui/dialog.html`, `ui/dialog.css`, `ui/dialog.js`).
- Not implemented in this unit: bridge/self-test callbacks and bridge queue; those remain outside the current limited implementation unit. Full P-01 bridge self-test evidence is therefore not yet claimable.

### Prerequisites

- Windows x64 machine with SketchUp Pro 2027 `27.0.267` (Ruby `3.4.9`).
- Repository working tree with the implemented extension files; no changes staged or committed required for the manual run.
- Ruby Console available for capturing errors; screenshot/recording tool available.

### Steps

1. Record exact environment: SketchUp version/build (`27.0.267`), Ruby version (`3.4.9`), Windows build, CPU/RAM/disk, date/time UTC, operator.
2. Prepare the extension package: create an `.rbz` (zip) containing `electropro.rb`, `lib/`, `ui/`, and `locales/` from the repository root with their relative paths preserved. Install it through **Extension Manager → Install Extension**, ensure **ElectroPro** is enabled, and fully restart SketchUp. (For a Ruby Console smoke test only, `load '<repo>/electropro.rb'` followed by `load '<repo>/lib/electropro/main.rb'` is possible, but it is not a substitute for Extension Manager installation/auto-load evidence.)
3. Open **Extensions → Open ElectroPro** (the exact command label comes from `locales/en.json` in this implementation). Verify no exception appears in Ruby Console.
4. Verify the **ElectroPro** dialog opens with the title `ElectroPro`, the `Phase 1 UI skeleton` shell, sidebar panels (`Project`, `Spatial`, `Selection`), status bar `UI skeleton ready`, and CSS/JS loaded (the layout is styled and status text updates; check for broken resource paths). The current UI shell text is static English; RU/UK resources exist and are covered by pure-Ruby catalog tests, but live UI locale switching is not implemented in this unit.
5. Close the dialog and reopen it at least 3–5 times. Verify no duplicate menu commands, no duplicate toolbar buttons, no exception, and dialog reopens cleanly.
6. Run a full SketchUp restart: close SketchUp completely, reopen, verify the extension auto-loads and **Extensions → Open ElectroPro** works again. Capture Ruby Console log and screenshots of Extension Manager, menu, toolbar and dialog.
7. Record actual results, exceptions, screenshots and logs. Do **not** record `PASSED` for M-01/P-01 until execution and review are complete and any bridge/self-test requirements are separately satisfied.
8. Attach evidence files to the validation record: environment data, screenshots, Ruby Console log, result note, date/operator.

### Pass/fail record fields

- Environment verified: `YES/NO` (exact versions)
- Extension registered/loaded: `YES/NO`
- Menu/toolbar command present and unique: `YES/NO`
- Dialog open/reopen 3–5 times: `YES/NO`
- Full SketchUp restart reload: `YES/NO`
- Ruby Console exceptions: none / list
- Screenshots/logs attached: `YES/NO`
- Overall M-01/P-01: `PASSED / FAILED / BLOCKED` — reviewer/date

## 2. M-03 / P-05 — Storage/Sync Full-Restart Evidence Procedure

### Current implementation coverage

- Storage/sync implementation is **not included** in this limited implementation unit. This procedure is prepared for the later authorized storage/sync unit; it is **not executable against the current skeleton**.
- M-03/P-05 is required before storage/sync implementation sign-off; do not mark it passed until the storage/sync code exists and the test is executed and reviewed.

### Required procedure after storage/sync implementation is authorized

1. Record exact environment and repository revision/evidence identifier.
2. Create/save a local project (`SKP` + `.electropro` sidecar/manifest/sync state) on Windows 2027 baseline; verify local-filesystem-only scope (D-P1-05).
3. Close SketchUp completely; reopen SketchUp and open the same project; verify `.electropro` manifest/data files are readable and match the saved SKP checkpoint/content hash.
4. Verify sync state after restart (`SYNCED`/`SKP_DIRTY`/`SYNC_ERROR`/`RECOVERY_REQUIRED` as appropriate) and that no silent data loss, duplicate entity, or revision reset occurs.
5. Verify read-only destination behavior under D-P1-04: fail closed, preserve old destination, clear persistence error, no silent atomic-replace of read-only file.
6. Verify `saved_at` behavior under D-P1-06: Q-25 semantics unchanged; no unsupported save-observer mechanism claim; record limitation.
7. Capture screenshots/logs/result data and record actual outcome; do not use macOS/Windows 2024–2026 assumptions.

## 3. Evidence Boundary

This file is a prepared procedure, not evidence of a passed test. M-01/P-01 and M-03/P-05 remain **NOT PASSED** until actual execution and review. No SketchUp GUI is available in the current execution environment; the environmental blocker is recorded in `docs/development_status.md`.
