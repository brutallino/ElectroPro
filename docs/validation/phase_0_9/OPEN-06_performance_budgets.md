# OPEN-06 — Performance Budgets and Benchmark Methodology

- Status: **OWNER-APPROVED METHODOLOGY — 2026-12-27 (D-P1-07; `OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27`); numeric performance budgets DEFERRED; OPEN-06 not resolved; performance gate not passed; Phase 1 has NOT started**
- Priority: **Medium**
- Phase: 0.9
- Related: RISK-01, RISK-09, RISK-13, RISK-19; OPEN-06; P-02/P-04/P-05/P-06/P-07/P-08/P-10 evidence
- Constraint: no numeric budget is approved by this document or by prototype code; measured data are Windows baseline evidence only

## Owner decision recorded — 2026-12-27 (D-P1-07)

**OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27 — D-P1-07 (OPEN-06 Performance Methodology):** the documented benchmark methodology and reference-environment approach are approved. Numeric performance budgets are deferred until benchmark evidence is collected. Representative workloads and repeatable measurements remain required. Do not invent numeric budgets or mark performance gates passed. OPEN-06 remains unresolved for benchmark evidence/numeric-budget approval; performance gates remain not passed. This decision does not start Phase 1 or authorize gated implementations; **Phase 1 has NOT started.**

## 1. Evidence status

### 1.1 Measured (VERIFIED on Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`, 2026-12-26; run2/run3/run4)

All timings are from `Process.clock_gettime(Process::CLOCK_MONOTONIC)` via `BenchmarkHelpers`; SKP/JSON sizes and environment are captured in `result.json`. Windows OS build/CPU/RAM are not captured (Ruby API gave only `x64-mswin64_140`), so these measurements are **platform-conditioned baseline**, not hardware-neutral thresholds.

| Workload / dataset | Measurement | Evidence |
|---|---:|---|
| P-10 small_house (100 devices, 300 segments): build / route rebuild | 0.018 s / 0.011 s | `P-10` run2 `dataset_results[small_house]` |
| P-10 small_house save / open SKP (approx 360 KB) | 0.164–0.173 s / 0.725–0.748 s | `P-10` run2 repeats |
| P-10 small_house AttributeDict read/parse (400 records) | 0.0025–0.0027 s | `P-10` run2 |
| P-10 small_house JSON export/import parse | generate 0.00052–0.00058 s; parse 0.0006 s; JSON 215 531 B | `P-10` run2 |
| P-10 large_house (1000/3000): build / rebuild | 0.353 s / 0.296 s | `P-10` run2 |
| P-10 large_house save / open SKP (approx 412 KB) | 0.178–0.185 s / 0.729–0.744 s | `P-10` run2 |
| P-10 large_house Attr read (4000 records) | 0.0246–0.0325 s | `P-10` run2 |
| P-10 large_house JSON (2 171 513 B) generate/parse | gen 0.0063–0.0065 s; parse 0.0097 s | `P-10` run2 |
| P-10 small_commercial (5000/15000): build / rebuild | 6.280 s / 5.785 s | `P-10` run2 |
| P-10 small_commercial save / open SKP (1 258 299 B) | 0.320–0.335 s / 0.972–1.034 s | `P-10` run2 |
| P-10 small_commercial Attr read/parse (20 000 records, 40 chunks) | 0.156–0.205 s | `P-10` run2 |
| P-10 small_commercial JSON (11 021 495 B) gen/parse | gen 0.034–0.042 s; parse 0.051–0.105 s | `P-10` run2 |
| P-10 small_commercial validation after reopen | 0.052–0.077 s | `P-10` run2 |
| P-02 chunked AttributeDict write/read 10 000 records (1 361 797 B) | write 0.0769 s; read 0.0461 s | `P-02` run3 |
| P-02 large string write 5 MB, 1 MB, 100 KB | 0.0186 s / 0.00415 s / 0.00074 s (round-trip PASS) | `P-02` run3 |
| P-05 JSON 10 000 records (1 361 797 B): generate/parse/canonical hash | 0.0101 s / 0.0106 s / 0.1509 s | `P-05` run2 |
| P-05 SKP save (332 333 B) | 0.159 s | `P-05` run2 |
| P-04 create 1000 instances / save / reopen / persistent_id lookup | 1.692 s / 0.185 s (405 451 B) / 0.681 s / 0.0979 s (1000) | `P-04` run4 |
| P-06 1000 placements (raycast + transform + add_instance) | 1.599 s (1.599 ms/placement) | `P-06` run4 |
| P-07 initial build 1000 segments / full rebuild 1000 / incremental 10 | 4.933 s / 0.291 s / 0.0026 s | `P-07` run2 |
| P-08 HtmlDialog payload round-trip 1 KB / 100 KB / 1 MB / 10 MB | 6.1 ms / 8.5 ms / 42.1 ms / 380 ms | `P-08` run2 |
| P-08 100 sequential / 10 in-flight / timer progress / blocking progress | 828.3 ms / 494.1 ms / 2046 ms (10 events) / 2172.6 ms (20 events) | `P-08` run2 |
| P-11 CSV generate/write/read/parse; minimal XLSX write/verify | <0.004 s; 0.00097 s / 0.0052 s | `P-11` run2 |

### 1.2 Observed variability and limitations
- P-10 `variation_percent` (two repeats): save 3.7–5.4%, open 2.0–6.2%, validation 5.9–35.5%, attribute read 6.6–27.6%, JSON export 2.7–20.8%, JSON import parse 0.35–69.5%. The 69.5% outlier is `small_commercial` JSON import/parse; cause not established (GC/measurement noise/cache), not hidden.
- `Process.times` measured user/system CPU (user 40.39–58.25 s, system 27.14–27.84 s across cumulative P-10) but **max RSS is not exposed** by Ruby `Process.times`; memory budget measurement method missing.
- Only one Windows machine and SketchUp 2027 were tested. No macOS, no SketchUp 2024, no different CPU/RAM; no network shares (P-05 UNC not done); no concurrent multi-user/multi-tab stress.
- Builder/rebuild loops in P-10 do not isolate SketchUp redraw/UI; `BenchmarkHelpers` uses Ruby clock, not SketchUp profiler.

### 1.3 Not measured (must not be claimed)
- Search by UUID (domain index) at scale; P-04 measured only `find_entity_by_persistent_id` 1000 entries; no domain UUID index/reconciliation benchmark.
- Route traversal/topology queries, connection search, DRC validation, reconciliation of 1000 duplicates, mass geometry update/rebuild of 15 000 segments under realistic routing, Excel/LibreOffice XLSX export/import time, UI responsiveness during long operations, cold-start loading of large SKP with P-10 geometry + full domain records, memory usage.
- No benchmark for macOS.

## 2. Benchmark methodology (approved 2026-12-27 — D-P1-07; benchmark evidence not yet collected/implemented)

### 2.1 Datasets / sizes

| Tier | Synthetic project scope (minimum) | Purpose |
|---|---|---|
| Small | 100 devices / 300 route segments (existing P-10 small_house) | interactive responsiveness baseline |
| Medium | 1 000 devices / 3 000 segments (existing large_house) | typical residential/commercial |
| Large | 5 000 devices / 15 000 segments (existing small_commercial) | target large project |
| Stress | 2–4× Large (e.g., 10 000–20 000 devices / 30 000–60 000 segments) or multi-building | capacity/guardrail; not assumed supported |

Each dataset must be reproducible from a generator/versioned fixture; include realistic counts of Terminals (e.g., devices × avg terminals), connections, routes, cable runs/conduits/sections; avoid measuring only geometry with empty electrical/route domain.

### 2.2 Workloads to benchmark
1. Project open/load from SKP (cold after SketchUp startup vs warm) and JSON snapshot validation/import parse.
2. Project save (normal save) and Save As; SKP size, JSON size, memory.
3. Domain entity read/list (all devices/spaces/routes/cables/connections) via Application queries (no model mutation).
4. Mass component placement (P-06 style) and geometry rebuild/update (P-07/P-10).
5. UUID search/lookup: `find_entity_by_persistent_id` vs own domain index; reconciliation scan/plan for duplicates (P-04 style).
6. Route construction and traversal; graph validation; cable/conduit length recalculation (invalidation).
7. Connection search/topology queries; electrical/control connection validation; DRC on datasets (read-only, not mutate project).
8. Reconciliation of missing/duplicate/corrupt geometry and repair/rebuild; no silent data deletion.
9. JSON canonical generation/parse/hash/export/import; conflict detection.
10. CSV and XLSX export (multi-sheet, formatting, totals, groupings) — measure generation and Excel/LibreOffice open manually.
11. HtmlDialog bridge payloads/sequential/in-flight/progress/timeout (P-08 baseline).
12. Mass geometry update/delete/purge and Undo/Redo cycles (measure undo stack cost; detect leaks/observer overhead).

### 2.3 Measurement protocol
- Warm-up run excluded; minimum 5 measured repeats (P-10 used 2; increase for budgets), median + p95 + max; report raw values, not only averages.
- Record `BenchmarkHelpers` clock (`CLOCK_MONOTONIC`), `Process.times` user/system CPU, external process RSS (OS tool) and SKP/JSON bytes, entity counts, chunk counts, Ruby/SketchUp/OS/CPU/RAM/disk/CEF versions.
- Separate cold-start vs warm; separate Ruby compute vs SketchUp redraw; avoid GC noise: explicitly force/settle GC only if documented; report GC environment; run same dataset after fresh SketchUp restart for load/save baseline.
- Run on dedicated machine/profile with no other heavy load; record background processes/antivirus/OneDrive exclusions for file I/O.
- Store raw `result.json`/logs per platform in `docs/validation/phase_0_9/benchmarks/<platform>/<date>/` (or evidence archive), reproducible generator version, not hand-edited numbers.
- For cross-platform comparison, run identical fixtures on Windows and macOS with same SketchUp major/minor; never convert Windows numbers into macOS budgets without measurement.

### 2.4 Budget classes and derivation (no arbitrary numbers)
Separate four classes in reports:
1. **Measured baseline** — actual values on a named environment; no pass/fail by itself (only informational/baseline).
2. **Assumed/provisional target** — owner-approved hypothesis derived from measured baseline + margin and user expectations; must be marked `RECOMMENDATION`.
3. **Approved budget** — signed off by owner for a named supported environment class; regression gate; must have rationale and measurement source.
4. **Degradation criterion** — relative regression threshold vs last approved baseline on same environment (e.g., allow measured variability plus explicit tolerance after 5+ repeats; no threshold until variability measured).
- Suggested derivation procedure (recommendation, not approved numbers): collect ≥5 repeats on at least one Windows and one macOS reference machine; compute median/p95; define regression tolerance from observed variability (e.g., p95 + margin) and absolute user-facing ceiling only after owner approval; record CPU/RAM/disk so budgets are hardware-conditioned. Any budget below measured p95 must be justified by a planned optimization, not by aspiration.
- Do not set hard budgets for Stress tier until a representative fixture and memory measurement exist; treat Stress as capacity exploration.

### 2.5 Initial candidate gates for owner discussion (RECOMMENDATION ONLY — NOT APPROVED)
Because P-10/P-02/P-05/P-04/P-06/P-07/P-08 produced concrete Windows baseline data, the following *discussion starting points* may be used by owner to choose later budgets (derive after ≥5 repeats on both OS):
- Small dataset: interactive operations should be assessed against a few hundred ms, open/save against ~1 s; Medium/Large should remain within a few seconds for open/save and tens of seconds for full build/rebuild based on observed 6.28 s build for 20k entities, but **exact numbers require owner approval and macOS repeats**. Do not encode these as release gates yet.
- Bridge: P-08 10 MB in 380 ms and 100 sequential 828 ms can be used to choose a production payload cap (likely chunking below 10 MB; exact cap owner decision).
- P-10 variability outlier (69.5% JSON import parse) must be re-measured (≥5 repeats) before any regression threshold; an absolute threshold below that observed p95 would cause false failures.

## 3. Known limitations / blockers for performance gate

- No external max-RSS/memory measurement; no macOS/2024 evidence; no Large/Stress domain fixture (P-10 datasets contain synthetic component/edge geometry and JSON attributes, not full Terminal/Circuit/Connection/Route/Cable domain graph; P-10 explicitly uses synthetic_performance_record).
- No DRC/reconciliation/UUID-search benchmarks; P-10 measures component/edge counts only.
- No XLSX/Excel timing (only minimal XLSX structural generation).
- UI responsiveness during long SketchUp operations not instrumented (blocking callback in P-08 unexpectedly delivered progress events; need longer/real workloads and macOS test).

## 4. Recommendation

1. Do not approve numeric release budgets yet; approve the benchmark methodology and fixture scope; run a Phase 0.9/1 benchmark extension (not production functionality) with ≥5 repeats, realistic domain graph, memory monitoring, Windows 2027 + macOS, and record baseline per environment.
2. Use P-10/P-02/P-05/P-04/P-06/P-07/P-08 values as Windows baseline only; label candidate ceilings as `RECOMMENDATION` until owner sign-off and macOS repeat.
3. **Owner decision recorded 2026-12-27 — D-P1-07 (`OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27`):** documented benchmark methodology and reference-environment approach approved; representative workloads and repeatable measurements remain required; numeric performance budgets deferred until benchmark evidence is collected; do not invent numeric budgets or mark performance gates passed. OPEN-06 remains unresolved for benchmark evidence/later numeric-budget approval; no numeric budget or performance gate is approved/passed in this package.
