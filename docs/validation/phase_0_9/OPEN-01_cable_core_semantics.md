# OPEN-01 — CableCore Semantics (Deferred Domain Decision)

- Status: **DEFERRED — owner/domain decision required before multi-circuit core implementation**
- Priority: **Deferred (Medium/Low for Phase 1)**
- Related: ADR-015 (Accepted — Mandatory), Q-05/Q-06, INV-18/INV-19/INV-21, `data_model.md` §6, `api_contracts.md` CableService
- Phase 0.9 does not change ADR-015 or Q-06; no production implementation.

## 1. Existing approved baseline

- ADR-015/Q-05: Route/Segment/Node (logical) are separate from CableRun/ConduitRun (physical); a CableRun may pass through multiple ConduitRuns and unenclosed sections; a ConduitRun may contain multiple CableRuns; boundaries need not align; containment is per CableInstallationSection (working name); lengths calculated separately.
- Q-06/INV-18: one Circuit may contain many CableRuns; a CableRun belongs to **at most one** Circuit (optional); CableCore is architecturally supported for cores of different circuits with assignment details TBD; `CableCore.circuit_uuid` nullable; `ElectricalConnection.cable_core_uuid` nullable.
- Current data model:
  - `CableRun`: `entity_uuid`, `circuit_uuid` (nullable), catalog snapshot, properties, derived `length_mm`;
  - `CableCore`: `entity_uuid`, `cable_run_uuid`, `core_index`, `cross_section_mm2`, `color`, `circuit_uuid` (nullable), properties;
  - `ConduitRun`: physical conduit, `route_spans`, no cable list except via sections;
  - `CableInstallationSection`: `cable_run_uuid`, `route_uuid`, `route_span`, `conduit_run_uuid` (nullable), `installation_method`, properties;
  - `ElectricalConnection`: `from_terminal_uuid`, `to_terminal_uuid`, `circuit_uuid` nullable, `cable_core_uuid` nullable;
  - `ControlConnection`: separate from ElectricalConnection (ADR-016/Q-09).

## 2. Scenario analysis

| Scenario | Physical description | Circuit/core requirement | Does CableRun need multiple Circuits? |
|---|---|---|---|
| Single-phase line | 2–3 core cable L/N/PE from one circuit | One Circuit; all cores same circuit; CableRun.circuit_uuid set; CableCore per core same circuit or nullable | No |
| Three-phase line | 4–5 core cable from one 3-phase Circuit (`phases=3`) | One Circuit; phase/neutral/PE cores same circuit; CableRun.circuit_uuid set; CableCore detail same circuit | No (phase count is Circuit property, not multiple circuits) |
| Multi-core power cable with spare cores | Some cores unused/spare | Main core(s) one Circuit; spare cores `circuit_uuid=null`; no cross-circuit | No |
| Separate signal/control core in same power cable | Physical cable contains power cores + signal/control conductor | Power core(s) on Circuit A; signal core may belong to another circuit/control circuit or no circuit; connections may reference `cable_core_uuid` | **Yes, core-level assignment may differ** |
| Cable with cores of different purposes (mixed cable) | Power + control/communication in one jacket | Multiple circuits/control assignments possible; CableRun single `circuit_uuid` cannot represent all | **Yes, if modeled as one physical CableRun** |
| Multiple cables in one ConduitRun | Independent cables share conduit | Each CableRun keeps own circuit/core semantics; ConduitRun has no circuit | No impact on CableCore |
| Conductor split/parallel runs | One circuit uses two parallel cables | Each CableRun can point to same Circuit; both CableRun.circuit_uuid same Circuit; cores same | No (multiple CableRuns allowed in one Circuit) |
| Multi-core cable with cores assigned to different circuits (e.g., two lighting groups in one multi-core cable) | Real mixed use | Core-level circuit assignment required; CableRun.circuit_uuid cannot be single source of truth | **Yes** |

### Conclusion
- For common single-phase/three-phase/residential lighting circuits, **one CableRun = one Circuit** (or no circuit) is sufficient; `CableRun.circuit_uuid` is enough, and CableCore is descriptive/detail (`core_index`, section/color) without forcing multi-circuit.
- Multiple circuits in a single physical CableRun are genuinely needed only for **mixed-use/multi-purpose cables** (power + signal/control or multiple circuits in one cable). This is not required for basic single-circuit residential MVP; attempting to finalize mixed-cable rules now risks premature complexity and conflicts with Q-06's open TBD.
- Core-level assignment must not be guessed from `CableCore.circuit_uuid` alone; `ElectricalConnection.cable_core_uuid` assignment details and whether a CableCore can contribute to multiple connections/circuits remain TBD per Q-06.

## 3. Options (for later owner decision)

### Option A — Minimal single-circuit CableRun + descriptive CableCore (recommended for Phase 2 MVP)
- Keep `CableRun.circuit_uuid` as the only circuit membership for a CableRun (0..1 Circuit).
- `CableCore` records physical core details; `CableCore.circuit_uuid` is optional metadata for display but must equal `CableRun.circuit_uuid` or be null in v1.0 schemas unless owner enables multi-circuit; `ElectricalConnection.cable_core_uuid` may reference a core within a CableRun assigned to the same circuit (or null until assigned).
- Mixed-use cable with cores of different circuits is either modeled as separate CableRuns (with documented physical grouping limitation) or not supported until a later schema version.
- Pros: simple, matches ADR-015/Q-06 existing CableRun rule; predictable calculations/DRC; Phase 2 can implement CableRun/ConduitRun/sections and core lists without waiting; backward compatible.
- Cons: mixed-use physical cable cannot be represented fully in one CableRun; user may need separate CableRuns in one ConduitRun and manual notes; later migration to core-level truth may need schema version.

### Option B — CableCore-level circuit assignment for mixed cables (future full model)
- Allow `CableCore.circuit_uuid` to differ from `CableRun.circuit_uuid`; define `CableRun.circuit_uuid` as optional primary/dominant circuit or require null when cores span circuits (owner decision). Enforce DRC: core circuit membership consistent with ElectricalConnection endpoints/circuits; CableRun length shared; core cannot be in multiple circuits unless explicit allowed; assignment commands `cable.assign_core_to_circuit` already exist in `api_contracts.md`.
- Pros: models mixed-use cables accurately; aligns with Q-06 architecture support.
- Cons: requires clarifying `CableRun.circuit_uuid` semantics (primary vs derived), ElectricalConnection/cable_core rules, DRC, UI complexity, schema migration; must not break single-circuit cases; not needed for nearest MVP.

### Option C — Split physical CableRun into logical per-circuit runs sharing a physical group/section
- Model each circuit as its own CableRun and link them via a physical cable assembly/group (new entity not in approved model); violates/minimally stretches ADR-015 notion of physical CableRun; adds entity with unclear ownership; not recommended (would require ADR change/owner decision).

### Option D — Defer and freeze nullable fields only
- Do not implement core-level circuit assignment in Phase 1/Phase 2 MVP; keep `CableCore` records and nullable fields in schema without exposing multi-circuit editing; implement only physical core metadata and spare cores; revisit in Phase 3 electrical connectivity when real mixed-cable workflows are defined. This is essentially Option A plus explicit deferral; recommended companion to A.

## 4. Recommendation

- **Status: DEFERRED** for full multi-circuit CableCore semantics; **no decision required before Phase 1** (Phase 1 has no Cable/CableCore).
- For Phase 2: adopt **Option A/D (minimal single-circuit CableRun + physical CableCore metadata; nullable fields retained for future extension)**, unless owner wants mixed-use cables in Phase 2, in which case a dedicated schema/DRC design is required before Phase 2 implementation.
- Preserve Q-06/ADR-015 unchanged; `CableRun` remains max 0..1 Circuit; no new entity types invented now.
- Before Phase 3 (electrical connectivity/connections) or before any mixed-cable feature, owner must decide:
  1. Whether one physical CableRun may hold cores belonging to multiple Circuits; if yes, semantics of `CableRun.circuit_uuid` (primary/dominant vs null when mixed).
  2. Whether a CableCore can be referenced by more than one ElectricalConnection/Circuit; uniqueness/validation rules.
  3. Whether ElectricalConnection must reference `cable_core_uuid` when connected terminals are on different devices through same cable, and how terminal-level connection maps to cores.
  4. Migration path from Option A single-circuit projects to Option B.
- Required future prototype/validation: pure domain tests/DRC and UI workflow for mixed-use cables; no SketchUp API dependency.

## 5. Evidence classification

- **VERIFIED (approved documentation):** Q-06/ADR-015 baseline, data model fields and nullable design; no SketchUp prototype needed for semantic decision.
- **UNVERIFIED:** detailed physical/standard rules for mixed-use cables; external standards requirements; user demand for mixed cables; ElectricalConnection-to-CableCore assignment details (Q-06 TBD).
- **DEFERRED / OWNER DECISION REQUIRED.** Not a Phase 1 blocker.
