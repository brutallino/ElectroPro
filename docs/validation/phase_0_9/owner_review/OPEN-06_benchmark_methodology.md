# OPEN-06 — Benchmark Methodology (Owner Review Supplement; No Numeric Budgets)

- Status: **OWNER-APPROVED METHODOLOGY — 2026-12-27 (D-P1-07; `OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27`); numeric performance budgets DEFERRED; OPEN-06 not resolved; performance gate not passed; Phase 1 has NOT started**
- Date: 2026-12-27
- Related: `docs/validation/phase_0_9/OPEN-06_performance_budgets.md`, RISK-01/09/13/19, P-02/P-04/P-05/P-06/P-07/P-08/P-10 evidence
- Explicit non-goal: no target/budget numbers are approved in this document or by prototype code. All numbers below are **measured Windows 2027 baseline** only.
- Owner decision recorded 2026-12-27 — **D-P1-07:** documented benchmark methodology and reference-environment approach approved; numeric performance budgets deferred until benchmark evidence is collected; representative workloads and repeatable measurements remain required; do not invent numeric budgets or mark performance gates passed.

## 1. Purpose and measured evidence

Provide a reproducible method to measure ElectroPro performance across operations and sizes, with clear separation of measured baseline, provisional targets (future owner approval), approved budgets (future), and degradation criteria. Baseline measurements exist only on Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`; Windows OS build/CPU/RAM were not captured; max RSS not available through Ruby; P-10 used 2 repeats and synthetic geometry/JSON records without full electrical/routing domain graph. macOS and SketchUp 2024 are **UNVERIFIED**.

Measured Windows 2027 baseline (source: P-02 run3, P-04 run4, P-05 run2, P-06 run4, P-07 run2, P-08 run2, P-10 run2):
- P-10 small_house (100 devices/300 segments): build 0.018 s, route rebuild 0.011 s, save 0.164–0.173 s, open 0.725–0.748 s, attr read/parse 0.0025–0.0027 s, JSON 215 531 B generate/parse <0.001 s.
- P-10 large_house (1000/3000): build 0.353 s, rebuild 0.296 s, save 0.178–0.185 s, open 0.729–0.744 s, attr read 0.0246–0.0325 s, JSON 2 171 513 B gen 0.0063–0.0065 s/parse 0.0097 s.
- P-10 small_commercial (5000/15000): build 6.280 s, rebuild 5.785 s, save 0.320–0.335 s, open 0.972–1.034 s, attr read 0.156–0.205 s, JSON 11 021 495 B gen 0.034–0.042 s/parse 0.051–0.105 s; SKP 1 258 299 B.
- P-02 chunked AttrDict 10 000 records (1 361 797 B): write 0.0769 s, read 0.0461 s; 5 MB string write 0.0186 s.
- P-05 JSON 10k generate/parse/canonical hash 0.0101/0.0106/0.1509 s.
- P-04 1000 instances create 1.692 s, save 0.185 s, reopen 0.681 s, persistent_id lookup 0.0979 s.
- P-06 1000 placements 1.599 s (1.599 ms/placement).
- P-07 initial build 1000 segments 4.933 s, full rebuild 0.291 s, incremental 10 0.0026 s.
- P-08 payload 1KB/100KB/1MB/10MB = 6.1/8.5/42.1/380 ms; 100 seq 828.3 ms; 10 in-flight 494.1 ms; timer progress 10 events 2046 ms; blocking progress 20 events 2172.6 ms.
- P-10 variation between 2 repeats: save 3.7–5.4%, open 2.0–6.2%, validation 5.9–35.5%, attr read 6.6–27.6%, JSON export 2.7–20.8%, JSON import parse 0.35–69.5% (outlier; re-measure).

These are **measured baseline** only; no pass/fail thresholds are defined.

## 2. Fixtures and sizes

| Tier | Minimum fixture scope | Notes |
|---|---|---|
| Small | 100 devices / 300 segments (P-10 small_house), realistic terminals (~2–4 per device), connections, spaces/floors, cable runs/conduits/sections | interactive baseline |
| Medium | 1 000 devices / 3 000 segments (large_house) + domain graph | typical residential/commercial |
| Large | 5 000 devices / 15 000 segments (small_commercial) + domain graph | target large project |
| Stress | 2–4× Large (e.g., 10 000–20 000 devices / 30 000–60 000 segments / multi-building) | capacity/guardrail; not assumed supported |

Fixtures must be versioned/reproducible generators, no personal data, include realistic Terminals/Connections/Circuits/Panels/ProtectionDevices/Routes/Segments/CableRuns/Cables/Cores/Conduits/Sections, not only P-10 synthetic records/edges. Record fixture version, counts, SKP/JSON bytes.

## 3. Workloads

1. Project open/load SKP cold (fresh SketchUp) and warm; JSON snapshot validation/parse/import (explicit) timing.
2. Project save normal and Save As; SKP/JSON sizes; save response/journal overhead (ADR-019) separately.
3. Domain entity read/list queries: devices, spaces, routes, cables, connections, circuit panel summaries; count 0/all pages.
4. Mass component placement (P-06) and geometry projection build/update/rebuild (P-07/P-10); mass geometry update/delete/purge.
5. UUID search/lookup: `find_entity_by_persistent_id` vs domain UUID index; duplicate/UUID reconciliation scan and plan; 1000 duplicates.
6. Route build/traverse/graph validation; segment/cable/conduit length recalculation/invalidation.
7. Connection search/topology validation; ElectricalConnection/ControlConnection queries; panel/circuit/protection validation; DRC run (read-only no mutation) and findings generation.
8. Reconciliation of missing/orphan/duplicate geometry and explicit repair (performance and no silent deletion).
9. JSON canonical generate/parse/hash/export/import/conflict detection.
10. CSV and XLSX export generation (multi-sheet/formatting/totals/groupings); Excel/LibreOffice manual open timing/screenshots (not Ruby-only).
11. HtmlDialog bridge payloads/sequential/in-flight/progress/timeout (P-08 baseline).
12. Undo/Redo cycles + operation journal/checkpoint overhead (ADR-019) and observer callback overhead.

## 4. Measurement protocol

- Environment capture required: SketchUp exact version/build, embedded Ruby version/patch/platform, CEF UA/version, OS name/build/architecture, CPU model/cores, RAM, disk type/free space, GPU if relevant, locale, background load/antivirus/OneDrive exclusions, test profile.
- Warm-up run excluded; ≥5 measured repeats per workload/dataset; report median, p95, max, min, raw samples, variation; no averaging hides outliers; exclude no valid samples silently.
- Clocks: `Process.clock_gettime(Process::CLOCK_MONOTONIC)` per operation; `Process.times` CPU user/system; external OS RSS sampler (e.g., PowerShell/ps/vm_stat/tasklist or external process) because Ruby `Process.times` lacks max RSS; record peak RSS; SKP/JSON bytes; entity/record counts; chunk counts; GC state/env.
- Separate cold-start vs warm; separate Ruby computation vs SketchUp redraw/UI; for UI/bridge measure event delivery latency/gaps and UI responsiveness (timer progress vs blocking); note P-08 blocking callback behavior anomaly (delivered 20/20 events despite sleep) and test longer operations.
- Same fixture and workload implementation on Windows and macOS; separate results; no conversion of Windows baseline to macOS budget. macOS run mandatory before cross-platform budget/claim.
- Store raw `result.json`/logs/screenshots per environment in evidence archive; no manual editing of numbers; scripts/prototype harness versioned.
- For file I/O tests specify local NTFS/APFS vs network/UNC; P-05 UNC unverified; separate them.

## 5. Budget classes (no numbers approved)

1. **Measured baseline:** actual values on named environment; informational; no pass/fail by itself.
2. **Provisional target (RECOMMENDATION):** owner/hypothesis value derived from baseline + margin/user expectation; must be labeled and not used as release gate until approved.
3. **Approved budget:** owner-signed ceiling/target for a named environment class; has rationale, measurement source, repeat count, margin, regression tolerance.
4. **Degradation criterion:** relative regression limit vs last approved baseline on same environment; derived from observed variability (after ≥5 repeats), not before; require explanation if exceeded.
- Procedure for future approval: collect ≥5 repeats on ≥1 reference Windows and ≥1 reference macOS environment; compute median/p95; propose budgets from measured p95 + justified margin (owner approves); any lower target requires planned optimization/acceptance; no numeric budget for Stress until representative fixture and memory measurement exist.
- Suggested discussion only (not approved) candidate gates: Small interactive operations in sub-second range, open/save around 1 s; Medium/Large open/save few seconds, full build/rebuild tens of seconds based on 6.28 s for 20k entities; Bridge payload maybe chunk below 10 MB. These are **RECOMMENDATION ONLY** and must not be encoded as gates until owner approves after macOS repeats. P-10 69.5% outlier must be re-measured before any regression tolerance.

## 6. Known gaps / risks

- One Windows machine only; OS build/CPU/RAM not captured; no macOS/2024; no network share; max RSS unavailable in Ruby; P-10 synthetic dataset lacks full domain graph; P-10 only 2 repeats; outlier 69.5%.
- Not measured: domain UUID index search, DRC, reconciliation, full route/connection search, mass geometry update/delete/purge with domain objects, XLSX full generation/Excel open time, memory, long-running UI, observer/journal overhead.
- Performance budgets deferred/unapproved (OPEN-06; D-P1-07): methodology/reference-environment approach approved 2026-12-27; numeric budgets deferred until benchmark evidence; representative workloads and repeatable measurements required; no arbitrary numbers and no performance gate passed. `testing.md`/`roadmap.md` synchronized to distinguish approved methodology from deferred numeric budgets; production/platform gates remain.

## 7. Recorded Owner decision and remaining actions — 2026-12-27

**Recorded decision — D-P1-07 (`OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27`):** documented benchmark methodology and reference-environment approach approved; numeric performance budgets deferred until benchmark evidence is collected; preserve requirement for representative workloads and repeatable measurements; do not invent numeric budgets or mark performance gates passed. This decision does not start Phase 1 or authorize gated implementations; **Phase 1 has NOT started.**

**Remaining pending work/gates (not passed):**
1. Collect benchmark evidence using the approved methodology and representative Small/Medium/Large/Stress fixtures (including realistic electrical/routing domain graph); benchmark extension evidence not yet collected.
2. Execute reference-environment measurements with ≥5 repeats, external RSS/memory method and environment capture; actual evidence still pending; Windows/macOS reference-platform validation required before cross-platform budget/claims.
3. Finalize exact budget-approval/regression-tolerance/workload-release-gate details later with benchmark evidence and separate Owner approval; no numeric budgets currently approved.
4. Preserve OPEN-06 unresolved and performance gates not passed until evidence/budget approval; no arbitrary numbers encoded as gates.
