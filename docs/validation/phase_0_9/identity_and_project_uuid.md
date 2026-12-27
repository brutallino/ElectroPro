# Identity Architecture — `project_uuid`, `entity_uuid`, `model.guid`, `persistent_id`, `instance_path`

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (D022-01…D022-06 recorded; `storage_document_uuid` deferred D022-06/not required for Phase 1; implementation/validation gates remain; ADR lifecycle remains Proposed/not formally Accepted). **OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27** recorded for D-P1-01…D-P1-08: temporary Windows-only development baseline (D-P1-01); limited initial Phase 1 scope (D-P1-02); M-01/M-03 evidence before corresponding sign-offs (D-P1-03); read-only fail-closed policy (D-P1-04); local filesystems only/UNC deferred (D-P1-05); Q-25 unchanged/`saved_at` mechanism deferred (D-P1-06); OPEN-06 methodology approved/numeric budgets deferred (D-P1-07); mandatory module gates/no implicit waivers (D-P1-08). **Phase 1 has NOT started.** Validation, implementation and platform compatibility are not completed; Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) is the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED.
- Priority: **High**
- Related issues: OPEN-09, OPEN-10; ADR-004 (Proposed), Q-10/Q-11/Q-12/Q-24; `data_model.md` §2/§11; `geometry_spec.md` §2/§4
- Evidence: Phase 0.8 P-04 run2/run4, P-09 run2, P-06 run4; Windows 2027 only

## 1. Identifier separation (mandatory; unchanged from approved model)

| Identifier | Scope | Authority | Never use for |
|---|---|---|---|
| `project_uuid` | Logical ElectroPro project | Domain/ProjectService; stored in SKP manifest/root marker and JSON manifest | `model.guid`; file path; geometry naming |
| `entity_uuid` | Domain entity identity (ComponentInstance, Terminal, Route, etc.) | Ruby-generated UUID v4; persisted in domain records/model attributes | SketchUp `persistent_id`; definition name |
| `model.guid` | SketchUp model/document identifier | SketchUp API diagnostic only | Project identity, references, sync key, revision |
| `persistent_id` | Geometry locator within a SketchUp model session/file | SketchUp API; must be validated via `GeometryReference` | Business identity, cross-file identity |
| `instance_path` | Path to nested SketchUp entity | SketchUp API/geometry adapter; persisted as geometry reference | Domain relation/parent UUID |

The approved semantics of `project_uuid` and `entity_uuid` (data_model §2, Q-10) are not changed. This document proposes only how project identity is stored/detected across file operations and how geometry refs recover.

## 2. Verified behavior of SketchUp 2027 / Windows

### 2.1 VERIFIED on Windows 2027 (SketchUp Pro `27.0.267`, Ruby 3.4.9)
- `Sketchup::Model#guid` exists and returns a string (`P-01` environment probe `model_guid=true`).
- **`model.guid` changed after reopen:** P-04 run4 `before=c2a0e202-c776-4349-bba7-916ef0ac4cdc`; `after_reopen=92d574c4-58f4-40b8-ad08-e9498b7332e2`; P-04 run2 similarly `before=4d6056e2-...` → `after_reopen=de943f87-...`; P-09 run2 Save As `guid_before`/`guid_after` changed.
- **`model.guid` changed after Save As:** P-04 run4 `after_reopen=92d574c4-...` → `after_save_as=6318a1c1-0166-4cea-b2ae-3fc6a129082e`; P-04 run2 `86a026fe-...` → `6bb42a6d-...`.
- `persistent_id` survived save/reopen (P-04 1000/1000 lookup, 0.098 с), Save As/reopen, and delete+Undo (persistent_id `69187` restored); nested `instance_path` `["P04_Root","P04_Nested"]` resolved after reopen (P-04 run4).
- `find_entity_by_persistent_id` exists and resolved 1000/1000 in P-04 run4 (`lookup_supported=true`).
- Copy/paste of `P04_Root` in the same model duplicated all 1000 `entity_uuid` attribute values on copied ComponentInstances (P-04 run4 manual scan `entity_count=2000`, `duplicate_count=1000`). This is an attribute-copy fact, not a `persistent_id` or `model.guid` measurement (copy changed persistent ids/paths; model.guid not logged for copy).
- P-09 automated `make_unique` changed definition name and preserved instance UUID/snapshot/transform; manual copy/paste scan run2 saw 0 extra instances (inconclusive; see OPEN-09).

### 2.2 PARTIALLY VERIFIED / UNVERIFIED by requested operation

| Operation | `model.guid` behavior | Evidence/status |
|---|---|---|
| Create new SKP / new model | Value exists; whether new blank model gets new guid vs reused template guid not systematically compared | **PARTIALLY VERIFIED** (P-01/P-04 show guid exists; P-04 captured initial value) |
| Normal Save (same path) | Not separately measured; P-04 first save followed by reopen changed guid, but normal Save in same open model was not isolated | **UNVERIFIED** |
| Save As | Changes after `model.save(new_path)` | **VERIFIED Windows 2027** (P-04 run4; run2) |
| Close + reopen same SKP | Changes after `open_file`/reopen | **VERIFIED Windows 2027** (P-04 run4; P-04 run2; P-09 run2 Save As) |
| Copy SKP file at filesystem level, then open | Not tested; cannot assume `model.guid` identifies the file copy vs original | **UNVERIFIED** |
| Copy objects inside same model | `model.guid` presumably unchanged (same model); not explicitly logged; object UUID attrs copied; persistent ids/paths differ | **UNVERIFIED for guid; attribute duplication VERIFIED for P-04 group copy** |
| Restore from `.skb`/backup file | Not tested | **UNVERIFIED** |
| Open project in another SketchUp version (2024 vs 2027) | Not tested; only 2027 Windows available; macOS absent | **UNVERIFIED** |
| `model.guid` after Save As in P-09 | Changed in run2 (`d7edb63a-...` vs `35806520-...`? values captured by save_as check) | **VERIFIED changed** (P-09 run2 measurements) |

### 2.3 API documentation
Official `Sketchup::Model#guid` documentation (ruby.sketchup.com/Sketchup/Model.html, accessed 2026-12-26) defines `guid` as the model's GUID; no guarantee of stability across Save As/reopen is stated. Our Windows 2027 tests prove instability in tested scenarios; do not generalize to all versions/platforms without test.

## 3. Recommendations — Owner-approved architectural direction (D022-01…D022-06, 2026-12-27; implementation/validation gates remain)

### 3.1 Where to store `project_uuid`
- `project_uuid` is created once by `ProjectService` at project creation and stored in:
  1. SKP `ElectroPro_Data` model-level manifest and `ElectroPro_Root` attributes (`project_uuid`) — so SKP remains authoritative;
  2. JSON snapshot `manifest.json` and every domain record's `project_uuid` (existing model contract);
  3. optional sidecar operation journal entry keyed by `project_uuid` (OPEN-04).
- It must never be read from `model.guid`, file name, folder name, or `persistent_id`.
- On Save As continuation, `project_uuid` should be preserved (same logical project in new file); on logical fork/copy, explicit command may create a new `project_uuid`; default Save As should not silently mutate project identity.

### 3.2 Detecting SKP cloning
- No reliable SKP-internal flag distinguishes “Save As continuation” from “OS copy of SKP”, because the copied SKP contains the same attributes/project_uuid; `model.guid` changes on reopen in tested cases but is not guaranteed and is not known for pure file copy.
- Detection signals (Owner-approved D022-03 baseline; tests remain gates):
  1. `project_uuid` + `schema_version` + `manifest.content_hash` + `last_saved_revision` inside SKP;
  2. sidecar journal/snapshot path association in `.electropro/manifest.json` and operation journal (path, last seen `model.guid`, timestamps);
  3. two files claiming same `project_uuid` with incompatible content_hash/journal state;
  4. `storage_document_uuid` is **deferred D022-06/not required Phase 1** and not an active signal; see §3.3.
- Detection result is a conflict/finding, never auto-merge/auto-import. If `project_uuid` matches but content hash/revision/journal differs, set `SYNC_ERROR`/`RECOVERY_REQUIRED` and require user choice.

### 3.3 Distinguishing a copy from continuation
- **Owner-approved direction (D022-01…D022-06, 2026-12-27):** treat `project_uuid` as sole logical project identity; treat each SKP file path + sidecar service journal as a storage location/instance; one-writer/conflict policy; no automatic merge/identity rewrite. **D022-06 deferred optional operational `storage_document_uuid`; it is not required for Phase 1 and is not active behavior.** If separately adopted later it would be non-domain operational metadata (stored in SKP manifest + sidecar, excluded from domain content_hash, never replacing `project_uuid`); a future separate Owner decision must define Save As/copy/restore behavior. Without it, conservative conflict prompts apply and no automatic detection of all copies is claimed; byte-identical copies may be indistinguishable.
- Current Phase 1 posture (**Owner-approved D022-06: defer `storage_document_uuid`; not required Phase 1**): use sidecar path + content_hash + last seen `model.guid` + journal; accept that pure file copies with absent sidecar cannot be distinguished from same project; show conservative conflict prompt “same project found in another file; continue/refresh or treat as copy/fork” rather than guessing; byte-identical copies may be indistinguishable; no automatic copy detection claim.
- Default behavior (**Owner-approved D022-02/D022-03/D022-05**): Save As = same logical project continuation (`project_uuid` unchanged), no shared mutable Journal; sidecar copy/new journal snapshot only after explicit save-as handling with exact transfer policy deferred D019-08/D022-02; filesystem copy = same `project_uuid` but if sidecar absent/conflicting, one-writer/conflict prompt/read-only; never silently overwrite either sidecar/json or steal lock; explicit backup-first restore/no auto-import/overwrite/merge; tests remain gates.

### 3.4 Same `project_uuid` in different files
- Do not auto-sync/import between files (Q-14). Show `PROJECT_IDENTITY_CONFLICT` with paths/hashes/revisions; user chooses:
  - continue one file and refresh/abandon sidecar for the other;
  - treat other as explicit Fork/new logical project: **Owner-approved D022-02 requires an explicit operation and new `project_uuid`**; no automatic identity rewrite/merge; entity-UUID migration/audit details and tests remain implementation gates; Fork functionality may remain disabled/deferred until implemented; `forked_from`/audit transfer policy is a deferred implementation detail (D019-08/D022-02), never a silent identity rewrite;
  - cancel.
- **Owner-approved D022-03/D019-07:** only one writer may write sidecar/journal; second instance read-only/conflict prompt/SYNC_ERROR; no shared mutable Journal; no automatic merge/sync/import/lock stealing; local lock cannot coordinate independent copies across devices/disconnected storage; conflict UI/locking tests remain gates.

### 3.5 How to use `model.guid`
- Use only as **diagnostic/session hint** in logs, `GeometryReference.model_guid` validation (warning/repair), and conflict UI (“model identifier changed”); never as identity/authority, never as JSON sync key, never for copies/import decisions.
- On reopen, `model.guid` may differ from last saved reference; reconcile geometry by `entity_uuid`/`persistent_id`/`instance_path`, not by model.guid. Register a new diagnostic model_guid in session; do not invalidate project UUID.
- If SKP is copied with same project content, model.guid difference is not sufficient to declare fork; see §3.2.

### 3.6 How to use `persistent_id`
- `persistent_id` remains a geometric locator only; `GeometryReference` stores `(entity_uuid, entity_type, geometry_role, model_guid [diagnostic], entity_persistent_id, instance_path, transform, geometry_version)`.
- On open/reconcile, validate references by UUID/type/role/project and root marker; `persistent_id` alone never establishes identity. P-04 shows lookup fast (1000/1000 in 0.098 с) and stable across tested save/reopen/Save As/Undo; still can change on copy/rebuild/deletion/recreation.
- `instance_path` stores path parts/entities for nested geometry; use along with persistent id and validate; path names alone are unsafe (users can rename groups), use marker/UUID attributes.

### 3.7 Recovering references after geometry loss/change
1. Read project manifest/root marker (`project_uuid`, `root_version`, `schema_version`); if missing/corrupt, stop, offer recovery from JSON snapshot/backup with explicit user command, never auto-import/overwrite.
2. Load domain records and `geometry_refs` index; scan model geometry tree for `entity_uuid`/type/role attributes and root markers.
3. Match by `entity_uuid` + entity type/role + project UUID; if match found with changed persistent_id/path/transform, update `geometry_refs` (persisted metadata; new revision) via reconciliation command.
4. If missing geometry for active domain entity: report finding; rebuild projection from domain via GeometryService inside command (UUID preserved) or user accepts geometry deletion? never delete domain data silently; tombstone only explicit command.
5. If orphan geometry/UUID not in domain: report duplicate/orphan; quarantine/accept as copy via OPEN-09; never silently delete domain data or duplicate instances.
6. If duplicate UUIDs: use OPEN-09 policy.
7. If geometry_version mismatch: report version conflict; rebuild/upgrade only explicit command; preserve old geometry until accepted.
8. If model.guid mismatch only: record diagnostic, do not invalidate geometry references; revalidate by UUID/persistent_id/path.
9. Save/reopen: persist repair/mapping findings and new revision/updated_at via OPEN-04; `SYNC_ERROR`/reconciliation findings in manifest if unresolved; never silently choose copy by larger revision (Q-14).

## 4. Owner decisions recorded (2026-12-27) and remaining implementation/validation questions

**Recorded 2026-12-27:** D022-01 `project_uuid` sole logical identity, `model.guid` diagnostic, `persistent_id`/`instance_path` locators only; D022-02 Save As continuation preserves `project_uuid`, explicit Fork/new logical project creates new `project_uuid` (Fork may remain disabled/deferred; no automatic identity rewrite/merge); D022-03 one-writer/conflict policy (no auto merge/sync/import/lock stealing; local lock cannot coordinate independent copies across devices/disconnected storage); D022-04 explicit GeometryReference recovery/quarantine/no silent deletion; D022-05 backup-first/no auto-import/overwrite/merge, explicit restore new revision/Journal never decreases; **D022-06 defer `storage_document_uuid`, not required for Phase 1**; Q-17 baseline `(project_uuid, request_id)` confirmed/no extension. Remaining technical questions/tests: fork entity-UUID migration/`forked_from` implementation, conflict UI/stale-lock/OS locking, backup restore/new-file identity details, cross-version/macOS; these are implementation/validation gates, not reopened architecture choices. **D-P1-01** temporary Windows x64 SketchUp Pro 2027 `27.0.267` / Ruby `3.4.9` development baseline; macOS remains target but UNVERIFIED; Windows 2024/2025/2026 UNVERIFIED; separate platform validation required before support claims; not permanent platform change. **D-P1-03/04/05/06/D-P1-08** record M-01/M-03 evidence before corresponding sign-offs, read-only fail-closed destination policy, local-only/UNC deferral, Q-25/`saved_at` mechanism deferral and mandatory module/production gates; Phase 1 has NOT started; OPEN-10 remains unresolved for tests/gates.

## 5. Remaining tests

- Measure `model.guid` for normal Save (same path), filesystem copy then open, `.skb` restore, cross-version open, Windows/macOS; record as evidence; do not assume. D-P1-01 temporary Windows-only development baseline applies to development; macOS and Windows 2024/2025/2026 remain UNVERIFIED until separate platform validation for support claims.
- Controlled copy/paste of a single P-09 ComponentInstance (see OPEN-09) and whether attributes copy.
- Save As twice / copied project in two folders simultaneously (multi-tab conflict) and sidecar/journal locking per OPEN-04.
- Missing/corrupt `project_uuid` and `persistent_id` rebuild recovery tests.

## 6. Evidence classification and proposed ADR

- **VERIFIED (Windows 2027):** model.guid changes after reopen and Save As; persistent_id stable through save/reopen/Save As/Undo; copy group duplicates entity_uuid attrs.
- **PARTIALLY VERIFIED:** normal Save/guid; copy SKP file; restore backup; cross-version/macOS.
- **UNVERIFIED:** native ComponentInstance copy attribute behavior; OS copy detection; multi-tab conflict; journal recovery.
- **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27:** `project_uuid` sole logical identity; `model.guid` diagnostic; `persistent_id`/`instance_path` locators; Save As continuation preserves `project_uuid`, explicit Fork new identity; one-writer/conflict/no auto merge; explicit GeometryReference recovery/quarantine/no silent deletion; backup-first/no auto-import/overwrite/merge; **`storage_document_uuid` deferred D022-06 and not required for Phase 1**; Q-17 baseline `(project_uuid, request_id)` confirmed/no extension. Implementation and validation tests remain gates; formal ADR lifecycle remains Proposed/not formally Accepted.
- ADR-022 proposal: `proposed_adrs/ADR-022_proposal.md` — **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27**; formal ADR lifecycle remains Proposed/not formally Accepted; implementation/validation gates remain.


## Owner decision record — 2026-12-27

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 (D022-01…D022-06; Q-17 baseline):**

- D022-01: `project_uuid` sole logical project identity; `model.guid` diagnostic only; `persistent_id`/`instance_path` geometry locators only.
- D022-02: Save As continuation preserves `project_uuid`; explicit Fork/new logical project requires explicit operation and new `project_uuid`; no automatic identity rewrite/merge; Fork may remain disabled/deferred.
- D022-03: one-writer/conflict policy; no automatic merge/sync/import; no automatic lock stealing; local lock cannot coordinate independent copies across devices/disconnected storage.
- D022-04: explicit GeometryReference recovery/quarantine; no silent deletion; rebuild from authoritative domain source where possible; missing/corrupt project identity requires explicit recovery, not automatic identity replacement.
- D022-05: backup-first; no automatic import/overwrite/merge; explicit restore creates new revision/Journal and never decreases revision.
- D022-06: defer `storage_document_uuid`; not required for Phase 1; future adoption requires separate Owner Approval; no automatic detection claim for all copies; byte-identical copies may be indistinguishable.
- Q-17 cross-record: baseline `(project_uuid, request_id)` only; no namespace extension approved; repeated request in one established authoritative history returns original outcome without re-execution; if provenance/history ambiguity is detected, fail closed and require explicit resolution; no silent replay/execution/merge/identity rewrite/ownership/lock stealing on conflict.

Implementation details, platform validation and tests remain gates; no ADR lifecycle transition to Accepted and no Phase 1 authorization are implied by this record.
