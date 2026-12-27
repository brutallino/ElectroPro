# Owner Review — ADR-023 (PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION): Export Engine Strategy — CSV Always + XLSX

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Related: Q-23, RISK-18, ADR-014, P-11; `api_contracts.md` ExportService; `roadmap.md` Phase 4
- Baseline proposal: `docs/validation/phase_0_9/xlsx_export_strategy.md`, `proposed_adrs/ADR-023_proposal.md`
- Owner decision record: [OWNER_DECISION_SESSION.md](OWNER_DECISION_SESSION.md) and [owner_decision_checklist.md](owner_decision_checklist.md) (2026-12-27)

## 1. Исходная проблема

Q-23 требует CSV и XLSX (multi-sheet, formatting, totals, groupings, sheets `panels`, `protection devices`, `cables`, `conduits/cable channels`, `sockets/switches`, `luminaires`, `material summary`) в отдельном Export module. P-11 Windows 2027 (`SketchUp Pro 27.0.267`, Ruby `3.4.9`) подтвердил:
- stdlib доступны: `csv`, `zlib`, `json`, `rexml/document`;
- сторонние `zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri` — **недоступны** в SketchUp Ruby (`LoadError`);
- CSV round-trip с RU/UK/Unicode/BOM/кавычками/переносами/спецсимволами PASS (436 B; BOM 439 B);
- минимальный pure-Ruby OOXML XLSX на `zlib`: `probe.xlsx` 2 814 байт, 7 entries, 2 листа Devices/Cables, ZIP/CRC/XML structural PASS; содержит RU/UK-строки и `& < >`;
- Excel/LibreOffice Calc на целевых Windows/macOS **НЕ проверялись** (`excel_compatibility_verified=false`); локальный Linux LibreOffice 7.3.7.2 headless открыл минимальный `probe.xlsx` (не target);

Official RubyGems API + HEAD (accessed 2026-12-26; gem archive sizes are `.gem` Content-Length, not unpacked/RBZ size):

| Gem | Version | License | Runtime deps (RubyGems) | `.gem` archive size | Native ext / risk |
|---|---|---|---:|---:|---|
| `caxlsx` | 4.5.0 | MIT | `htmlentities`, `marcel`, `nokogiri`, `rubyzip` | 333 312 B | `nokogiri` native ext per platform/Ruby ABI; large transitive tree; requires vendoring native binaries for SketchUp 2024/2027 Windows/macOS |
| `axlsx` | 2.0.1 | MIT | `htmlentities`, `nokogiri`, `rubyzip ~>1.0` | not measured (older) | old dependency constraints, native nokogiri; not preferred |
| `write_xlsx` | 1.15.8 | MIT | `nkf`, `rubyzip` | 522 240 B | `nkf` extension/native availability risk; less rich than caxlsx |
| `rubyzip` | 3.9.0 | BSD-2-Clause | none | 72 192 B | pure Ruby (verify compatibility with embedded Ruby); ZIP only, no OOXML |
| `fast_excel` | 0.6.1 | MIT | `base64`, `ffi` (libxlsxwriter) | 429 568 B | native libxlsxwriter via FFI; Windows/macOS binaries and ABI risk |
| `nokogiri` | 1.20.0 | MIT (gem; transitive licenses not exhaustively reviewed) | — | 4 389 376 B | native extension; per-platform/Ruby binary rebuild required; huge packaging impact |
| `xlsx_writer` | 0.4.4 | MIT | `activesupport`, `fast_xs`, `murmurhash3`, `unix_utils` | not measured | heavy/native deps; old; not recommended |
| `spreadsheet` | 1.3.10 | GPL-3.0 | `bigdecimal`, `logger`, `ruby-ole` | not measured | GPL-3.0 incompatible/needs review; legacy .xls/SpreadsheetML, not Q-23 XLSX; reject |

Note: transitive license/size audit of all deps and unpacked footprints is **UNVERIFIED** until actual vendoring review.

## 2. Owner-approved architectural direction — CSV Always + Pure-Ruby OOXML XLSX (Option 1, 2026-12-27)

1. **CSV always available** in Export module on stdlib `csv`: UTF-8 (and optional UTF-8 BOM for spreadsheet apps), locale-aware formatting, safe quoting/newlines/Unicode; structured errors; independent of XLSX writer (separate code path/files); if XLSX fails, return structured error and keep CSV available/clearly not presented as XLSX.
2. **XLSX pure-Ruby OOXML+ZIP writer on stdlib `zlib`** in Export module (no third-party runtime dependency by default):
   - ZIP local/central headers/EOCD/raw deflate/CRC32/UTF-8 names; `[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, styles, worksheets; shared strings or inline strings; workbook calculation/properties;
   - multi-sheet Q-23 sheets; formatting (styles, fonts, fill, borders, column widths, freeze panes, autofilter, wrap text); numbers/dates with format codes; formulas and totals; grouping/outline levels; merged cells; page setup/print titles if required;
   - deterministic canonical input data; atomic temp→ZIP/XML validation→rename; no external files inside SketchUp Operation (Export happens after/async per Q-15).
3. **Do not bundle third-party gems in Phase 0.9/Phase 1**. If pure-Ruby OOXML scope is rejected, owner may approve `rubyzip` (BSD-2 pure Ruby) + own OOXML as fallback; native gems (`caxlsx`/`nokogiri`, `write_xlsx`/`nkf`, `fast_excel`) require explicit owner-approved packaging/ABI strategy across SketchUp 2024/2027 Windows/macOS; no native binaries now.
4. **Export spike before production** (extend P-11): generate full Q-23 workbook fixture with required sheets/formatting/totals/groupings; verify Excel/LibreOffice; measure generation size/time/memory; validate ZIP/CRC/XML; test Windows 2027 and macOS; test Excel repair warnings.
5. No production export implementation in Phase 0.9; no dependency added/installed.

## 3. Реальная совместимость библиотек с Ruby внутри SketchUp

- **SketchUp 2027 Windows:** verified Ruby `3.4.9` (`+PRISM [x64-mswin64_140]`), stdlib `csv`, `zlib`, `json`, `rexml/document`; third-party gems absent. Pure-Ruby prototype code ran successfully in this runtime.
- **SketchUp 2024+:** official SketchUp release notes state 2027 upgraded embedded Ruby from 3.2.2 to 3.4.9; exact 2024/2025/2026 embedded Ruby versions must be confirmed on target machines and not assumed from Windows 2027 tests. Ruby 3.2 vs 3.4 ABI matters for native gems (nokogiri/nkf/ffi).
- **macOS:** not tested; CEF/Qt changes in 2027 and Ruby embedding are platform-specific; pure Ruby is portable in principle but must be verified.
- **Gems inside SketchUp:** none of caxlsx/write_xlsx/rubyzip/axlsx/nokogiri/fast_excel were installed/tested in SketchUp Ruby; `require` fails as expected (not installed). Compatibility of pure Ruby code with SketchUp Ruby sandbox/$LOAD_PATH and RBZ packaging remains **UNVERIFIED** until a controlled packaging spike.

## 4. Лицензии и транзитивные зависимости

- Pure-Ruby own OOXML writer: only project code + Ruby stdlib (check Ruby/zlib licenses in RBZ notice—Ruby is BSD-style; include third-party notices if vendored).
- `write_xlsx`/`caxlsx` MIT but transitive dependencies each have their own licenses (htmlentities, marcel, nokogiri, rubyzip, nkf, ffi, libxlsxwriter?) — exhaustive audit not done; `spreadsheet` GPL-3.0 is a serious compatibility risk; not recommended.
- `rubyzip` BSD-2-Clause allow commercial distribution with attribution/notice; pure Ruby.
- RubyGems metadata accessed 2026-12-26; versions/sizes can change; pin exact versions only if owner approves dependency (not now).

## 5. Минимальный корректный XLSX и integrity

- P-11 minimal XLSX: 2 sheets Devices/Cables, 7 entries, ZIP local/central/EOCD, raw deflate, CRC32, UTF-8 names, XML parts parsed by REXML; `zip_magic_ok`, `zip_entries_valid`, `required_entries_present`, `xml_parse_ok` PASS in Windows 2027 run2.
- Contents: Devices rows with RU/UK/EN names and numbers; Cables rows with Cyrillic/U+0400 text and `& < >`; XML escaping validated structurally (REXML parse).
- Minimal probe is **not production-complete**: styles.xml is minimal (no rich formats), no sharedStrings optimization, no formulas/totals/groupings/merged cells/freeze panes/column widths, no large workbook stress; `workbook.xml` lacks calc settings/full app metadata; Excel may repair/warn—must test. ZIP writer covers basic archive only (no ZIP64, large >4GB, encryption, data descriptors); production generator must define limits and validate before write.
- Local Linux LibreOffice 7.3.7.2 headless opened minimal probe; Windows/macOS Excel/LibreOffice not verified.

## 6. Unicode и локализация

- VERIFIED Windows 2027 P-11 CSV: RU/UK/Unicode, BOM preserved; CSV uses UTF-8 and BOM variant.
- VERIFIED minimal XLSX XML parse with Cyrillic/Ukrainian/`& < >`; local LibreOffice export of minimal probe? P-11 run2 only structural; local preflight earlier confirmed LibreOffice HTML/CSV with Cyrillic (not target).
- Production XLSX must use UTF-8 XML (`<?xml ... encoding="UTF-8"?>`), XML-escape `& < > " '`, preserve Unicode in shared/inline strings, locale-aware number/date formats per export language (independent of UI language), column widths/wrap for long Cyrillic text, and deterministic export locale selection. Excel/LibreOffice actual glyph/encoding verification on Windows/macOS is **UNVERIFIED**.

## 7. Формулы, форматирование и несколько листов

- P-11 verified two sheets (Devices/Cables) structurally; no verified formulas/formatting/totals/groupings/merged cells/outlines.
- Pure-Ruby implementation must generate valid styles (`cellXfs`, `numFmts`, fonts, fills, borders), formulas with cached values (totals), outline grouping (`outlineLevel`, `summaryBelow/Right`), sheet relations/content types for each sheet, workbook calcPr, shared strings; verification against Excel/LibreOffice required for each feature. Any missing feature must be reported/limited, not silently omitted.
- CSV fallback has no formatting/sheets/formulas; must be clearly documented/selected as CSV, not masqueraded as XLSX.

## 8. Открытие в Excel/LibreOffice

- **Current status:** local Linux LibreOffice 7.3.7.2 headless opened minimal `probe.xlsx` (exit 0, both sheets/Cyrillic via HTML/CSV export) — NOT Windows/macOS, NOT Microsoft Excel.
- **UNVERIFIED:** Excel Windows/macOS opening/repair warnings; LibreOffice Calc Windows/macOS; formatting/totals/groupings rendering; large files; formula recalculation; Excel protected view/security warnings unrelated to file validity.
- Required manual validation matrix: Excel Windows 365/2021/2024? (record exact version), LibreOffice Calc Windows version, Excel/LibreOffice macOS versions; screenshots, warning text, sheet list, Cyrillic/numbers, formulas/totals, open/save round-trip; if any failure, do not claim Q-23 compatibility.

## 9. Размер RBZ и упаковка

- Pure-Ruby implementation adds only project Ruby source files to RBZ; current P-11 prototype `run.rb` is ~19.7 KB (not production writer), `probe.xlsx` output small; full writer likely tens–hundreds KB source, no native binaries/gems. Exact RBZ size not measured until implementation; must measure final `.rbz` and document.
- Gem bundling sizes: `.gem` archives 72 KB (rubyzip) to 522 KB (write_xlsx) and nokogiri 4.39 MB archive; unpacked sizes and per-platform native binaries (nokogiri, nkf, ffi/libxlsxwriter) can multiply RBZ size and ABI matrix; exact unpacked/RBZ sizes **UNVERIFIED**.
- RBZ must work offline, with SketchUp extension loader and `$LOAD_PATH`; pure Ruby easiest; native binaries require per SketchUp/Ruby version/platform packaging and code signing/notarization considerations macOS; risk high.

## 10. Windows/macOS support

- Windows 2027 verified pure-Ruby prototype only; Windows 2024 not tested; macOS not tested. CSV stdlib verified Windows 2027 only; `csv`/`zlib` availability on macOS SketchUp 2024+ **UNVERIFIED** though likely stdlib—do not assert.
- Pure-Ruby OOXML writer avoids native ABI issues on both OS if no C extensions; must handle path separators/UTF-8 filenames/line endings and file APIs; atomic rename semantics may differ macOS (P-05 macOS unverified).
- Required: P-11/P-05 export path/atomic rename test on Windows/macOS, Excel/LibreOffice both OS, Ruby versions both SketchUp 2024/2027.

## 11. CSV fallback

- CSV must remain independent: no dependency on XLSX writer/OOXML/ZIP; module selector `export.format = csv|xlsx`; if XLSX generation fails, return structured error with details and explicit UI option “export CSV”; never produce `.xlsx` with CSV bytes.
- CSV limitations documented (single sheet, no formatting/totals/groups/formulas; UTF-8 BOM option; locale-specific delimiter considerations? Q-23 portable CSV likely comma/UTF-8; owner decision if delimiter locale-specific). P-11 CSV verified comma/UTF-8/BOM; plan tests for locale.

## 12. Обязательные инварианты

- Q-23 XLSX features only claimed after Excel/LibreOffice validation; CSV always functional independent fallback.
- No third-party runtime dependency without owner approval; no native extensions bundled without ABI/packaging approval; no gem installed in Phase 0.9.
- Export module separated from domain; export does not mutate project/geometry/revision; writes output files only outside SketchUp Operation; atomic validation/rename.
- UTF-8/Unicode preservation; deterministic data; locale-aware formatting; no arbitrary omission of Q-23 sheets/formatting.
- RBZ reproducible, offline, signed/notarized where required; no writes into extension install directory.

## 13. Совместимость с Q-01…Q-25 и ADR-015…ADR-018

- **Q-23:** directly satisfies direction; final compatibility pending implementation/verification. CSV fallback does not replace XLSX requirement.
- **Q-18/Q-12/Q-14/Q-15:** Export module ownership; no domain mutation; file writes outside Operation; export snapshot/data read-only.
- **Q-21:** export language independent of UI; ru/uk/en formatting; codes not translated.
- **Q-22/ADR-014:** separate tests/Excel/LibreOffice compatibility matrix Windows/macOS; prototype/unit not enough.
- **ADR-015…ADR-018:** no domain entity changes; export reads domain/projections (panels, cables, etc.) only.

## 14. Альтернативы

- Bundle `caxlsx`: rich formatting/multi-sheet/formulas, MIT, active; but nokogiri native extension + rubyzip/htmlentities/marcel, large RBZ/ABI risk across SketchUp 2024/2027 Win/macOS; not approved under Owner-approved ADR-023 direction; any future dependency requires separate Owner Approval and packaging/ABI/experiment gate.
- Bundle `write_xlsx`: MIT, decent features; nkf/rubyzip deps/native risk; less feature-rich; not preferred.
- `rubyzip` + own OOXML: pure Ruby BSD-2, avoids custom ZIP; adds small vendored dependency and version risk; acceptable fallback if owner rejects custom ZIP writer.
- `fast_excel`: native libxlsxwriter via ffi; high ABI/packaging risk; not recommended.
- CSV only: cannot satisfy Q-23; only fallback supplement.
- External converter/Office automation: requires installed Office, forbidden offline/portability; reject.

## 15. Оставшиеся непроверенные гипотезы и тесты

- UNVERIFIED: actual Excel/LibreOffice opening minimal and full XLSX on Windows/macOS; production formatting/formulas/totals/groupings; shared strings/large workbook; Unicode rendering in Excel; RBZ size/loading of vendored gem/native; embedded Ruby 3.2 (2024) compatibility of pure Ruby writer; macOS stdlib availability/behavior; atomic rename on macOS.
- VERIFIED (Windows 2027): stdlib csv/zlib/json/rexml availability, third-party gems absent, CSV round-trip, minimal XLSX structural/CRC/XML.
- Required experiments E-023-1: full Q-23 workbook prototype (pure Ruby), Excel/LibreOffice Windows screenshot/round-trip; E-023-2: RBZ packaging size/loading; E-023-3: macOS Excel/LibreOffice + Ruby 2024/2027; E-023-4: large workbook performance/memory/ZIP limits; E-023-5: formula recalculation/total caching behavior.

## 16. Owner decision recorded — 2026-12-27 / remaining implementation-validation questions

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — Owner decision: APPROVED — CSV Always + Pure-Ruby OOXML XLSX.**

Mandatory architectural direction:
1. CSV is the mandatory baseline export format.
2. XLSX is implemented using a Pure-Ruby OOXML engine.
3. Do not introduce a mandatory external runtime dependency solely for XLSX generation.
4. Preserve the agreed XLSX workbook structure, sheets, headers, formatting, totals and export content.
5. CSV export must remain available independently of XLSX engine availability.
6. XLSX failure must not cause data loss or prevent CSV export.
7. Do not claim Excel or LibreOffice compatibility until actual validation has been performed.
8. Validation must cover at least: OOXML structure and ZIP package integrity; cell types and values; Unicode and special characters; formula handling, where applicable; large export handling and resource limits.
9. Preserve RBZ packaging and SketchUp Ruby compatibility requirements.

Formal ADR lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation is not complete. Q-23/ADR-014/Q semantics remain unchanged.

**Remaining implementation and validation gates:** Pure-Ruby OOXML generation; ZIP/OOXML integrity; Excel validation; LibreOffice validation; Unicode and special characters; large export performance and memory; CSV fallback behavior after XLSX failure; SketchUp Ruby compatibility and RBZ packaging; E-023-1…E-023-5 experiments above. Excel/LibreOffice compatibility remains UNVERIFIED until actual target validation; no production XLSX claim is made. Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) remains the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED. Phase 1 has NOT started.
