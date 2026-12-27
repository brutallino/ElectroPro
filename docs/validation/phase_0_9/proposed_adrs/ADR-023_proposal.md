# ADR-023 (PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION): Export Engine Strategy — CSV Always + Pure-Ruby OOXML XLSX

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Date: 2026-12-26 (proposal); Owner decision recorded 2026-12-27
- Related: Q-23, RISK-18, ADR-014 (Proposed), P-11
- Supporting analysis: `docs/validation/phase_0_9/xlsx_export_strategy.md`

## Context

Q-23 mandates CSV and multi-sheet formatted XLSX with totals/groupings and specified sheets in a separate Export module. P-11 Windows 2027 run2 verified in SketchUp Ruby 3.4.9: `csv`, `zlib`, `json`, `rexml/document` available; `zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri` absent; CSV round-trip PASS; minimal pure-Ruby OOXML+ZIP XLSX (2 814 B, 2 sheets, 7 entries) structurally/ZIP/CRC/XML valid; Excel/LibreOffice on target Windows/macOS NOT verified. RubyGems metadata (accessed 2026-12-26): caxlsx 4.5.0 MIT requires nokogiri native; write_xlsx 1.15.8 MIT requires rubyzip + nkf; rubyzip 3.9.0 BSD-2 pure Ruby; fast_excel uses ffi/libxlsxwriter native; spreadsheet GPL-3.0 old format. SketchUp embedded Ruby differs across 2024/2027 (2027 upgraded 3.2.2→3.4.9 per official release notes), making native extension packaging risky.

## Original proposed decision (historical context; Owner decision recorded below)

1. Always provide **CSV** export on stdlib with UTF-8 BOM option, locale-aware formatting; explicit structured error and fallback if XLSX generation fails (CSV never silently presented as XLSX).
2. Implement **pure-Ruby OOXML+ZIP XLSX writer** inside Export module using stdlib `zlib` (no third-party runtime dependency in v1.0): multi-sheet, styles, column widths, number/date formats, totals/formulas, grouping/outline levels, shared/inline strings, atomic temp→validate(ZIP/CRC/XML)→rename; deterministic canonical data input from Export service.
3. Before production compatibility claims, extend P-11 export spike: generate all Q-23 sheets/formatting/totals/groupings; verify open in Microsoft Excel (Windows/macOS) and LibreOffice Calc (Windows/macOS) with screenshots/warnings; benchmark large reports/memory; validate ZIP/CRC/XML; ensure Windows/macOS.
4. Do not bundle third-party gems in Phase 0.9/Phase 1; if pure-Ruby writer scope is rejected, owner may approve **rubyzip (BSD-2, pure Ruby) + own OOXML** as fallback; native gems (`caxlsx`/`nokogiri`, `write_xlsx`/`nkf`, `fast_excel`) require explicit owner-approved packaging/ABI strategy across SketchUp 2024/2027 Windows/macOS; GPL-3.0/legacy .xls libraries not accepted.
5. Keep Export module separated from domain model; export language independent of UI language; errors structured/localized.

## Consequences

- No runtime gem/native ABI risk; works offline; full control over formatting; project owns OOXML maintenance and must invest in compatibility testing.
- Q-23 remains satisfied only after Excel/LibreOffice manual validation on target platforms; until then status Partially Verified.
- No production export implementation started in Phase 0.9; no dependency added.

## Alternatives

- Bundle caxlsx/write_xlsx/fast_excel: rich features but native/packaging risk; not approved under Owner-approved ADR-023 direction (2026-12-27); any future external runtime dependency requires separate Owner Approval and packaging/ABI strategy.
- CSV-only: cannot satisfy Q-23; only fallback supplement.

## Owner decision recorded — 2026-12-27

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

Formal ADR lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; architectural approval is not implementation or validation completion. Q-23/ADR-014/Q semantics remain unchanged.

**Remaining implementation and validation gates:** Pure-Ruby OOXML generation; ZIP/OOXML integrity; Excel validation; LibreOffice validation; Unicode and special characters; large export performance and memory; CSV fallback behavior after XLSX failure; SketchUp Ruby compatibility and RBZ packaging. Excel/LibreOffice compatibility is not claimed until actual target validation exists. Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) remains the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED. Phase 1 has NOT started.
