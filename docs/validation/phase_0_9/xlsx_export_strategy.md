# XLSX Export Strategy — Ruby/SketchUp Plugin

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (ADR-023: APPROVED — CSV Always + Pure-Ruby OOXML XLSX; formal ADR lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; OPEN-11 remains OPEN pending implementation/validation gates; not Implemented/Verified/Production-ready/Fully validated; Excel/LibreOffice compatibility UNVERIFIED; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Priority: **Medium**
- Related: Q-23 (mandatory CSV and multi-sheet XLSX), RISK-18/part RISK-01, P-11
- Evidence: P-11 run2 (Windows 2027), local Ruby 3.2.9/Linux preflight, RubyGems API metadata accessed 2026-12-26; no new dependency added in Phase 0.9

## 1. Requirements and constraints

Q-23 requires CSV and XLSX as separate Export Module capabilities: XLSX must support multiple sheets, formatting, totals, groupings and the specified sheets (`panels`, `protection devices`, `cables`, `conduits/cable channels`, `sockets/switches`, `luminaires`, `material summary`); CSV remains portable tabular fallback. SketchUp Pro 2024+ ships embedded Ruby with a version that changes across releases: P-01 Windows 2027 confirmed Ruby `3.4.9`; SketchUp 2024 may ship another Ruby (not verified in our environment; official release notes show 2027 upgraded 3.2.2→3.4.9). Any native-extension dependency must match each target Ruby ABI and both Windows/macOS architectures; RBZ packaging must work offline inside SketchUp without system Ruby.

### P-11 verified facts (Windows 2027 run2, SketchUp Ruby 3.4.9)
- Available stdlib: `csv`, `zlib`, `json`, `rexml/document` — all true.
- Unavailable third-party gems via `require`: `zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri` — all false in the tested SketchUp runtime.
- CSV round-trip with RU/UK/Unicode, BOM, quotes/special chars: PASS (436 B normal, 439 B BOM).
- Minimal OOXML XLSX generated with pure Ruby `zlib` (ZIP local/central headers, raw deflate, CRC32, 7 entries, two sheets): PASS structurally (`probe.xlsx` 2 814 B; ZIP/CRC/REXML parse); write 0.00097 s, verify 0.0052 s.
- **UNVERIFIED:** opening `probe.xlsx` in Microsoft Excel on Windows/macOS; opening in LibreOffice Calc on Windows/macOS; formatting/totals/groupings/shared strings/production sheet complexity; Excel repair warnings. `excel_compatibility_verified=false`.
- Local Linux preflight (Ruby 3.2.9 + LibreOffice 7.3.7.2 headless): minimal `probe.xlsx` opened and exported both sheets/ Cyrillic; this is not Windows/Excel evidence.

## 2. Option evaluation

### Option 1 — Pure-Ruby OOXML + ZIP writer using stdlib `zlib` (no runtime gem)
- **Ruby compatibility:** pure Ruby, works with Ruby 3.4.9 tested; no native extension ABI dependency; likely works on 2024 embedded Ruby if syntax compatible (verify target versions).
- **Windows/macOS:** pure Ruby, no platform binary; file encoding/paths in UTF-8 needed; no evidence on macOS yet.
- **License:** project code (no third-party licenses except Ruby stdlib `zlib`/`json` etc).
- **Dependencies/size:** zero external Ruby gems; only `zlib` (present in SketchUp Ruby per P-01/P-11); custom OOXML module code increases project source size.
- **Maintenance:** project team owns OOXML correctness; follows ECMA-376 subset; need regression fixtures and Excel/LibreOffice tests. Lower third-party churn.
- **Speed:** minimal generation ~0.001 s for 2 sheets/7 entries; production formatting/strings will add but likely sub-second for typical project reports; needs full-size benchmark.
- **Features:** full control over multi-sheet, styles, column widths, freeze panes, numbers/dates, merged cells, formulas, totals, groupings (outline levels), shared strings (or inline strings); implementation effort moderate-high (styles/formatting/grouping are substantial).
- **Multi-sheet/formulas/totals:** achievable; must implement formula caching/values for totals; verify Excel recalculation behavior; formulas are plain XML strings.
- **Opening Excel/LibreOffice:** requires manual validation for every OOXML feature; ZIP writer correctness strong in P-11 but full compatibility unverified. Avoid nonstandard zips; CRC/streaming tested only minimal.
- **Corruption robustness:** our writer can validate ZIP/CRC/XML before atomic rename; no third-party failure surface; implement atomic temp→validate→rename.
- **RBZ packaging:** simple—only project Ruby files; no native binaries or gem bundling issues; no Office needed.
- **Office independence:** fully autonomous; no Office required.
- **Assessment:** **RECOMMENDED** for v1.0 if owner accepts implementing OOXML writer incrementally; aligns with Q-23 and embedded Ruby portability; requires a Phase 4 export spike extended from P-11 (styles/totals/groupings/shared strings/Excel/LibreOffice validation) before production claim.

### Option 2 — Bundle `caxlsx` (MIT 4.5.0)
Official RubyGems metadata (accessed 2026-12-26): version 4.5.0, license MIT, runtime dependencies `htmlentities ~>4.3,>=4.3.4`, `marcel ~>1.0`, `nokogiri ~>1.10,>=1.10.4`, `rubyzip >=2.4,<4`; downloads ~59.2M; source github.com/caxlsx/caxlsx.
- Ruby/Windows/macOS: pure-Ruby gem code, but `nokogiri` has native extension per platform/Ruby version; SketchUp 2024 vs 2027 ABI differs (Ruby 3.2 vs 3.4 in 2027 release notes; our test only 3.4.9). Bundling native `.so`/`.dll` for all target SketchUp/Ruby/platform combos is a major RBZ/compatibility risk; `nokogiri` version compatibility with embedded Ruby unverified.
- License MIT (friendly); size large (nokogiri + rubyzip + dependencies); maintenance active, high adoption.
- Speed: acceptable for reports; full formatting/streaming; need benchmark and memory.
- Features/Excel/LibreOffice: mature styling, multi-sheet, formulas, charts, images; Excel/LibreOffice compatibility generally good but not verified in this environment; native ext risk is main.
- RBZ packaging: must vendor/patch pure Ruby + native nokogiri binaries per SketchUp version/platform; risk of ABI mismatch/security updates; not recommended unless owner approves dependency policy and a safe packaging path replaces nokogiri or proves matching native builds.
- Assessment: **rejected for v1.0 without owner-approved dependency strategy**; do not install in Phase 0.9.

### Option 3 — Bundle `write_xlsx` (MIT 1.15.8)
RubyGems metadata: version 1.15.8, MIT, runtime dependencies `nkf >=0`, `rubyzip >=2.4,<4`; downloads ~17.4M.
- `nkf` is a standard/extension library requiring native build/availability; rubyzip pure Ruby; packaging risk on SketchUp embedded Ruby/Windows/macOS; P-11 confirmed `write_xlsx`/`rubyzip`/`zip` gems are absent in SketchUp, so bundling required.
- Formatting/multi-sheet support exists but less rich than caxlsx; formulas/totals/groups need verification; license OK; maintenance active.
- RBZ: vendored gems + native `nkf` risk; if `nkf` absent/unmatched in SketchUp, failure. Not verified in SketchUp.
- Assessment: **not preferred**; could be evaluated only if pure-Ruby writer effort is rejected and owner accepts vendoring/native `nkf` risk.

### Option 4 — Bundle `rubyzip` (BSD-2-Clause 3.9.0) + own OOXML
- RubyGems metadata: rubyzip 3.9.0, BSD-2-Clause, runtime dependencies none, pure Ruby ZIP; P-11 confirmed `rubyzip` not installed in SketchUp but can be vendored pure Ruby.
- Pros: avoids hand-written ZIP central directory/deflate; mature; license BSD-2 compatible (preserve notice); pure Ruby.
- Cons: adds vendored dependency and version maintenance; our stdlib `zlib` ZIP writer in P-11 already works and is compact; rubyzip 3.x may use Ruby features compatible with 3.2/3.4 (verify); no OOXML formatting help.
- Packaging: vendor pure Ruby gem files in RBZ; no native extension; manageable.
- Assessment: **acceptable fallback** if maintainers prefer mature ZIP library over custom ZIP; still requires own OOXML writer and full Excel/LibreOffice verification.

### Option 5 — `fast_excel` (MIT, ffi/libxlsxwriter)
RubyGems metadata: 0.6.1, MIT, runtime deps `base64`, `ffi`; wraps libxlsxwriter via FFI; native library per platform; P-11 confirmed not installed. Requires native binaries for Windows/macOS and Ruby/FFI compatibility; high RBZ packaging risk; **not recommended** for embedded SketchUp extension unless owner approves native dependency toolchain. `xlsx_writer` (0.4.4, MIT, depends activesupport/fast_xs/murmurhash3/unix_utils) includes native `fast_xs`/`unix_utils` and heavy dependencies; not recommended. `spreadsheet` (GPL-3.0, old .xls/XLS) not suitable for Q-23 and GPL-3.0 license; reject.

### Option 6 — CSV-only fallback
- P-11 VERIFIED: stdlib CSV works in SketchUp Ruby 3.4.9 Windows with RU/UK/Unicode/BOM/special chars; small size/speed.
- Cannot replace XLSX: Q-23 explicitly requires multi-sheet formatted XLSX with totals/groupings. CSV can be always exported and offered as fallback if XLSX generation fails/unsupported, but it must be explicit limitation, not silent substitution. Recommended: always provide CSV in Export module; XLSX failure returns structured error and user-visible fallback option, never fake XLSX.

## 3. Comparison matrix

| Criterion | Pure OOXML (`zlib`) | caxlsx | write_xlsx | rubyzip + own OOXML | fast_excel/others | CSV only |
|---|---|---|---|---|---|---|
| Ruby 3.4.9 compatibility | Verified in P-11 minimal | Gem untested; native nokogiri ABI risk | Gem untested; nkf risk | Gem untested; pure Ruby likely | Native FFI/libxlsxwriter risk | Verified |
| SketchUp 2024+ Windows/macOS | Pure Ruby portable; verify 3.2/3.4 | Per-Ruby/platform native builds needed | native nkf/packaging risk | Pure Ruby portable; verify | Native binaries | Verified CSV; not XLSX |
| License | Project/stdlib | MIT (+deps licenses) | MIT (+nkf/rubyzip) | BSD-2-Clause | MIT/runtime native | stdlib |
| Size/dependencies | No gems; project code | Large with nokogiri/rubyzip | Medium with rubyzip/nkf | Small-ish gem + code | Native libs | None |
| Native extensions | None | nokogiri (native) | nkf (native) | None (rubyzip pure) | libxlsxwriter/FFI native | None |
| Maintenance/activity | Project-owned | Active, 59M downloads | Active, 17M | Active, 838M | Niche | stdlib |
| Speed | Minimal 0.001 s; production TBD | Production TBD | TBD | Similar OOXML cost | Native fast | Fast |
| Formatting/multi-sheet/totals/groups | Requires implementation; achievable | Rich built-in | Moderate | Requires implementation | Rich via libxlsxwriter | No formatting/sheets |
| Excel/LibreOffice open | Minimal unverified Windows Excel; Linux LO headless PASS | Not verified in SketchUp | Not verified | Same as pure OOXML | Not verified | Excel opens CSV; not XLSX |
| Corruption robustness | Validate ZIP/CRC/XML before atomic write | Library + validation | Library | rubyzip + validation | Native library | UTF-8 CSV validation |
| RBZ packaging | Simple (Ruby files) | Hard (native + deps) | Medium/hard (nkf) | Medium (pure gem files) | Hard (native libs) | Simple |
| Office independence | Yes | Yes | Yes | Yes | Yes | Yes |

## 4. Owner-approved direction and remaining gates (2026-12-27)

1. **Keep CSV always available** (verified stdlib path) with UTF-8 BOM option and locale-aware values; explicit error/fallback if XLSX fails.
2. **Implement XLSX as an internal pure-Ruby OOXML+ZIP writer based on stdlib `zlib`** in the Export module (Owner-approved architectural direction — 2026-12-27; formal lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**), incrementally covering Q-23: multi-sheet, styles/column widths/numbers/dates, totals/formulas, grouping/outline levels, shared strings or inline strings, atomic temp→validate→rename. No mandatory external runtime dependency solely for XLSX generation; no third-party runtime gem in v1.0 by default.
3. Before production claims, extend P-11 into an export spike that measures and validates:
   - required sheets and formatting/totals/groupings;
   - opening in Microsoft Excel on Windows and LibreOffice Calc on Windows/macOS, including warnings/repair behavior and Cyrillic/numbers;
   - large report generation speed/memory and ZIP/CRC/XML stress (100k cells, many sheets).
4. CSV is the mandatory baseline and must remain available independently of XLSX engine availability; XLSX failure must not cause data loss or prevent CSV export. Do not introduce a mandatory external runtime dependency solely for XLSX generation. Alternative rubyzip/gem/native packaging is not approved; any future dependency requires explicit Owner Approval and packaging/ABI strategy. Do not install any gem in Phase 0.9.

**Owner decision recorded 2026-12-27 — ADR-023: APPROVED — CSV Always + Pure-Ruby OOXML XLSX.** Preserve agreed XLSX workbook structure/sheets/headers/formatting/totals/content; do not claim Excel/LibreOffice compatibility until actual validation; validation must cover OOXML structure/ZIP integrity, cell types/values, Unicode/special chars, formulas where applicable, large export handling/resource limits; preserve RBZ packaging and SketchUp Ruby compatibility.

**Remaining implementation and validation gates:** Pure-Ruby OOXML generation; ZIP/OOXML integrity; Excel validation; LibreOffice validation; Unicode/special characters; large export performance/memory; CSV fallback after XLSX failure; SketchUp Ruby compatibility and RBZ packaging. Excel/LibreOffice target compatibility and production Q-23 features remain UNVERIFIED; OPEN-11 remains OPEN pending gates; Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) is the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED.

## 5. Remaining tests / evidence classification

- **VERIFIED (Windows 2027):** CSV stdlib round-trip; dependency availability; minimal pure-Ruby XLSX structural/ZIP/CRC/XML checks; local Linux LibreOffice headless open of minimal file (not target OS/Excel).
- **UNVERIFIED:** Excel/LibreOffice Calc open of `probe.xlsx` on target Windows/macOS; production formatting/totals/groupings; gem behavior inside SketchUp Ruby 2024/2027; RBZ vendoring; macOS; Excel repair warnings.
- **Status:** Owner-approved architectural direction 2026-12-27 — CSV Always + Pure-Ruby OOXML XLSX; formal lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates above remain open; OPEN-11 remains OPEN; Excel/LibreOffice compatibility not claimed until actual validation.
