# OPEN-09 — UUID Reconciliation after Copy/Paste

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (ADR-021: APPROVED with mandatory fail-closed reconciliation; formal ADR lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; OPEN-09 remains OPEN pending implementation/validation gates; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Priority: **High**
- Phase: 0.9 architecture analysis
- Related: ADR-004 (Proposed), Q-10/Q-11/Q-12/Q-24, INV-01/02/03/11–14/24/30/31; `geometry_spec.md` §2/§4; `data_model.md` §2/§4/§5/§9
- Evidence: P-04 run4 (`Windows_2027_run4`), P-09 run2 (`Windows_2027_run2`), P-07 run2 observers; Windows 2027 only

## 1. The P-04 / P-09 discrepancy

### 1.1 P-04 evidence (VERIFIED, Windows 2027 run4)
`P-04_identity/run.rb` creates a top-level `Sketchup::Group` `P04_Root` containing nested group `P04_Nested` with 2 `ComponentInstance` entities and 998 direct instances (1000 instances total), each carrying `ElectroProPrototypeP04` attribute `entity_uuid`.
- Manual copy/paste of `P04_Root` inside `P-04_identity_test.skp`, followed by `load '.../P-04_identity/scan_duplicates.rb'`, produced `P-04_identity/20261226T214002Z_x64-mswin64_140/scan_duplicates.json`:
  - `entity_count = 2000`, `duplicate_count = 1000`;
  - every child `entity_uuid` appears twice with two different root/nested persistent-id paths (e.g. `[69184,69186,69187]` and `[71211,69186,69187]`); nested instances also duplicated;
  - therefore native copy/paste of a Group **copied attribute dictionaries of nested ComponentInstances** and the scanner accurately detected 1000 duplicates.

### 1.2 P-09 evidence (PARTIAL / procedural inconsistency)
`P-09_components/run.rb` creates `ElectroPro_Root` → `Devices` group with 960 direct `ComponentInstance` + 20 assembly groups × 2 nested instances = 1000 instances; attribute `entity_uuid` is stored on ComponentInstance only (not on Groups); scanning uses `P09_components/scan_duplicates.rb` which walks Groups and collects `Sketchup::ComponentInstance` with `ElectroProPrototypeP09.entity_uuid`.
- Manual scan in run2 (`P-09_components/20261226T210356Z_x64-mswin64_140/manual_copy_paste_scan.json`) reports:
  - `model_path = .../P-09_catalog_components.skp`;
  - `instance_count = 1000`, `unique_uuid_count = 1000`, `duplicate_group_count = 0`.
- No extra instance was present in the scanned active model. The scan artifact contains no timestamped copy/paste action record or pre/post count beyond the JSON.

### 1.3 Why the results differ — what can and cannot be concluded

**VERIFIED facts:**
- P-04 copy/paste of a **Group** created 1000 duplicated UUIDs in the same model.
- P-09 manual scan captured a model with exactly 1000 instances and 0 duplicates; therefore **the scanned P-09 model did not contain a copy** at that moment.
- The P-09 automated “copy/paste clone” check (`copy_attributes_from` using Ruby `set_attribute`) passed but is **simulation**, not native UI copy/paste.

**Insufficient evidence to conclude:**
- The run2 session had multiple open SketchUp 2027 MDI tabs (`P-02_storage_test`, `P-04_identity_save_as`, `P-06_geometry_test`, `P-12_localization_annotations` visible in screenshot); the active/focused tab for the P-09 scan may not have been the tab where a paste was attempted, or the user may not have actually pasted a selected instance; no UI action log exists.
- P-09 copies a `ComponentInstance` (possibly a shared `Sketchup::ComponentDefinition` instance), while P-04 copies a parent `Group` containing instances. Native SketchUp may treat attribute copying differently for a top-level ComponentInstance vs a Group subtree; this is **UNVERIFIED** and cannot be decided from P-09 run2 because no duplicate count ever appeared.
- No controlled test has yet verified native copy/paste of a single P-09 ComponentInstance with pre/post count in the *same active model* and checked attributes on the new instance; therefore reliability must not be judged from either test alone.

### 1.4 Required controlled experiment (before implementation of reconciliation UI)

Test on Windows 2027 and macOS (one model per run, fresh tab, Ruby Console):
1. Create/load a model with 1 top-level `ComponentInstance` carrying `entity_uuid` and 2 Terminals; record instance count, persistent_id, UUID, terminal UUIDs.
2. In the same active model/UI, select that instance, Ctrl+C/Ctrl+V (not via Ruby) and confirm active model has 2 instances (check `entities.grep(ComponentInstance).length` in same model; save before/after if needed).
3. Run scan; record whether new instance exists, whether `entity_uuid`, definition link, and terminal attributes copied; repeat for copying parent Group, nested component, and copy between models.
4. Repeat on macOS; no conclusion from Windows applies to macOS.

## 2. Owner-approved mandatory fail-closed reconciliation policy (2026-12-27)

Core principle: **geometric duplication never permits silent domain duplication, and never duplicates electrical/control connections automatically.** Detection is read-only; any mutation requires a controlled user decision/command inside one SketchUp Operation; domain data is never silently deleted.

Policy rules:

1. **Detection of duplicate `entity_uuid`.** After project open, after any paste/duplicate transaction (deferred, never inside observer callback), after import/restore, and on explicit `reconcile` command, scan `ElectroPro_Root` and relevant model entities for `ElectroPro` UUID markers; compare with domain records and `geometry_refs`. Scope is one `project_uuid`; duplicates across different `project_uuid` files are handled by identity policy (`identity_and_project_uuid.md`), not silently merged.
2. **Original identification.** An occurrence is the original only if exactly one occurrence matches an active domain record/`geometry_ref` with same `entity_uuid`, type, `geometry_role`, and compatible `project_uuid` (and, when available, expected `instance_path`/persistent_id from last save). `persistent_id` order or creation index alone is never sufficient. If exactly one matches → original; if multiple/none match → ambiguous (rule 15).
3. **Copied instances.** Other occurrences with the same `entity_uuid` are candidate copies; record their `persistent_id`, `instance_path`, `geometry_role`, parent group, transform, geometry_version, type. A copied subtree is processed recursively; group copies must preserve copied nested structure but assign new UUIDs to copied domain entities (see rule 10).
4. **Assigning new UUIDs to copies.** On explicit user acceptance, generate new UUID v4 for each copy entity and dependent domain record; never reuse old UUID; write new `entity_uuid` attr and create new domain record with `created_at`/revision; preserve original UUID unchanged. UUID generation and mutation happen in one SketchUp Operation (one user command) with transaction/abort semantics.
5. **Preserve original UUID.** Original entity's UUID, Terminal UUIDs, connections, snapshot, geometry_ref remain untouched; no merge of copy into original.
6. **Terminal restoration.** Terminals are domain records owned by ComponentInstance (`Component` module) keyed by `(instance_uuid, code)`. For an accepted copied ComponentInstance, create new Terminal records (new `entity_uuid`, same template/code/function/positions snapshot from definition) bound to the new instance UUID; **never reuse source Terminal UUIDs**. Creation of new Terminals is local to the copied physical object and does not create connections. If user chooses “geometry only/no domain copy”, no Terminals/domain record are created (quarantine geometry).
7. **ElectricalConnection.** Never auto-duplicate. Source `ElectricalConnection` endpoints reference old Terminal UUIDs; if copy got new Terminals, pointing to source terminals would cross-link two physical objects incorrectly. Default: copied instance is **unconnected**. Optional explicit command `copy_with_electrical_connections` may create new ElectricalConnection records with new UUIDs only when user confirms both endpoint copies and reviews circuit membership; otherwise leave source connections unchanged and report a finding. Never silently duplicate `ElectricalConnection` or copy its `circuit_uuid` assignment automatically.
8. **ControlConnection.** Separate from ElectricalConnection; never creates ElectricalConnection and vice versa (ADR-016/Q-09). Default: copied instance has no ControlConnection. Optional explicit copy-with-control-wiring requires user confirmation and new UUIDs; `controlled_circuit_uuid` is validated but never auto-created; multiway switch definitions/terminals are copied via definition version snapshot.
9. **Other dependent domain entities.** For copied `ComponentInstance`: create new `ComponentInstance` record (same `definition_uuid`/`definition_version` reference unless explicit upgrade), new `Terminal`s if accepted, no automatic `ProtectionDevice`? If source instance has ProtectionDevice specialization, copying it should preserve functional_role/electrical snapshot only if user chooses full physical copy; ProtectionDevice record keyed by new `instance_uuid` (same new instance UUID), and `panel_uuid`/CircuitProtectionLink must NOT be automatically duplicated (would violate one main protection per Circuit); require explicit assignment by Electrical service. DRC findings and calculations are derived and recalculated. Catalog snapshot copied from source (critical properties captured at source snapshot or current definition version per explicit upgrade; recommended copy source snapshot so no silent catalog drift). Geometry-only copies without domain acceptance are marked orphan/quarantine and reported, not deleted.
10. **Nested instances.** Traverse copied subtree recursively; preserve parent/child geometry grouping; assign new UUID to each nested ComponentInstance (and nested Groups are geometry containers unless they are ElectroPro domain entities); update `instance_path` and `geometry_refs` for new persistent IDs; do not create duplicate domain records for non-domain nested groups unless markers say they are projects entities. Original subtree untouched.
11. **Copying whole groups/components.** If a copied group contains marker `electropro_root` or project nodes, detect duplicate root/marker conflict and quarantine/report; do not silently create second root or merge into existing root. Process group copy as a subtree: find source domain entities by UUID, preserve geometry hierarchy, generate new UUIDs for copied domain instances, keep definition links; if group has no domain UUID attrs, report duplicate/orphan geometry finding only.
12. **Undo/Redo.** Detection must be read-only and deferred outside observer callback; reconciliation mutation is a single explicit command/Operation, so native Undo restores pre-reconciliation duplicate attrs/geometry and removes new domain records? Domain records in SKP attrs roll back with Undo; service journal retains operation history per OPEN-04; after Undo the duplicate state may reappear and reconciliation must be re-run/user notified, not auto-assigned new UUIDs again without decision. Avoid duplicate reconciliation of the same copy in a tight loop: use an accepted-copy marker/journal entry keyed by source persistent_id/path + operation id; if Undo is detected, mark previous reconciliation undone and require new explicit confirmation or idempotent new UUID policy. Never silently reuse old new UUIDs if records were rolled back; design must be tested (Phase 1).
13. **Save/Save As.** Persist new UUIDs/domain records/geometry_refs in SKP; manifest/content_hash/revision updated by StorageService; external JSON snapshot not auto-overwritten; Save As clones project/file according to `identity_and_project_uuid.md`; duplicate findings unresolved at save are recorded in manifest/recovery metadata or block save? Recommended: do not block save, persist `reconciliation_findings` metadata; on reopen re-scan; never auto-import conflicting JSON.
14. **Reopen.** On open, run read-only duplicate scan before enabling destructive commands; compare domain index/geometry_refs/manifest; if duplicates/orphans found, surface reconciliation UI/finding; never silently delete domain records or duplicate them; if duplicate persisted across save/reopen, same policy applies; project_uuid/model.guid mismatch handled separately.
15. **Ambiguous original.** If no/ multiple occurrences match domain record, or source/target cannot be determined, do not mutate: create structured finding `UUID_RECONCILIATION_AMBIGUOUS` with paths/persistent_ids; quarantine/isolate only if user confirms; user chooses keep original / create copy with new UUID / cancel; no automatic deletion of geometry or domain records. Recovery requires explicit command and revision.

## 3. Step-by-step reconciliation algorithm (proposed)

**Trigger points:** (T1) project open after loading SKP/domain index (read-only scan); (T2) after any user paste/duplicate transaction, deferred post-transaction detection (observer only queues; no mutation); (T3) explicit `components.reconcile_geometry`/`project.validate_identity` command; (T4) before/after snapshot export validation (read-only). No detection inside `start_operation` callbacks that mutates.

**Detection phase (read-only, no revision):**
1. Verify active model/project context: `project_uuid` from root/manifest; if missing/conflict → finding `PROJECT_IDENTITY_CONFLICT`, stop auto reconciliation.
2. Load domain index: active ComponentInstance/Terminal/Circuit/Connection/ProtectionDevice records, tombstones, geometry_refs; build map `entity_uuid → record`.
3. Traverse `ElectroPro_Root` (by marker, not name only) recursively; collect geometry entities with ElectroPro markers; record `entity_uuid`, entity class, persistent_id, instance_path, parent, geometry_role, transform, geometry_version, definition marker.
4. Build `entity_uuid → occurrences` map. Classify:
   - `valid_unique`: one geometry occurrence + active domain record matching type/role/project;
   - `duplicate`: >1 occurrences;
   - `missing_geometry`: active domain record with no occurrence;
   - `orphan_geometry`: geometry occurrence with UUID absent from domain (not tombstoned);
   - `role_type_conflict`: domain record vs geometry role/type mismatch;
   - `ambiguous_original`: duplicate where original cannot be uniquely matched.
5. Produce `ReconciliationPlan` read-only with findings and proposed actions; return to UI/command; do not mutate/delete.

**Decision/execution phase (explicit user command, one SketchUp Operation):**
6. UI/presentation displays findings grouped by duplicate UUID, original candidate, copied occurrences, affected nested entities, Terminal/ElectricalConnection/ControlConnection impact; user chooses action per group (accept copy with new UUIDs / keep geometry only/quarantine / cancel); defaults: preserve original, no electrical connections copied.
7. Validate plan still matches current model (optimistic concurrency: content revision/revision journal; if changed, abort and rescan).
8. Create deterministic `reconciliation_id`/operation request_id; check idempotency journal (repeat returns stored result, no new UUIDs).
9. Open one SketchUp Operation (`components.reconcile_duplicate_uuids`):
   - for accepted copy subtree: recursively generate new UUID v4 for every copied domain entity/component instance; write `entity_uuid`/project marker attrs; create new ComponentInstance domain records (reference same definition version unless explicit known upgrade; catalog snapshot copied from source); create Terminals from template with new UUIDs bound to new instance; do NOT create ElectricalConnection/ControlConnection automatically; if child group copied, keep geometry hierarchy and update persistent IDs in `geometry_refs`; mark source untouched; create/mark geometry_refs; if source has ProtectionDevice specialization, create record with same new instance UUID only, no panel/circuit link auto; update manifest record counts/content hash after operation (outside Operation);
   - for “quarantine” chosen: mark group/entity isolated metadata attribute/tag (non-destructive) or leave as finding; never erase domain records automatically;
   - record finding state accepted/deferred/cancelled in service metadata/snapshot (outside Operation).
10. Commit; on exception `abort_operation`; no partial new UUIDs/domain records; report structured error.
11. Post-commit: Revision/Journal service increments revision/updated_at per OPEN-04; Storage manifest dirty; DRC recalculated/invalidated; UI event with new UUIDs; write reconciliation report log outside Operation.
12. Undo/Redo: if user Undo after commit, native Undo rolls back geometry attrs and model records; journal records new revision; reconciliation finding is re-detected on next scan; do not silently repeat mutation; user sees previous state and may re-run command. Redo restores reconciliation state; ensure journal/report consistent; test.
13. Retry/recovery: failed journal write after model commit handled by OPEN-04 recovery; if operation aborted no change; if model saved after reconciliation and later reopened, scan verifies; if manifest/content mismatch, mark SYNC_ERROR; no silent UUID regeneration.

**Protected invariants:**
- INV-01/02: one UUID per active entity; no duplicate active UUID accepted.
- INV-11: `(instance_uuid, code)` unique; copied Terminals new UUIDs; source untouched.
- INV-12/13: connections exactly two distinct terminals; no auto cross-creation.
- INV-14/15/16/17: circuit membership via Terminal+ElectricalConnection; no automatic circuit/panel/protection links for copies.
- INV-30/31: geometry reconciliation never silently deletes domain data/geometry; tombstones preserved.

## 4. Test scenarios required

| ID | Scenario | Expected |
|---|---|---|
| R-01 | P-04 group `P04_Root` copy/paste | 1000 duplicate groups detected; original + copy candidates; no auto mutation; after explicit accept copy gets 1000 new UUIDs, original preserved (Windows VERIFIED detection; reconciliation execution new) |
| R-02 | Single P-09 ComponentInstance copy/paste in same active tab | controlled pre/post count test; define expected attribute copying behavior (UNVERIFIED) |
| R-03 | Copy nested instance/Group containing nested instances | recursive new UUIDs for nested ComponentInstances; path/pids updated; original unchanged |
| R-04 | Copy instance with Terminals + ElectricalConnection | copy gets new Terminals; no ElectricalConnection auto; source connections unchanged; explicit copy-with-connections creates new links with new UUIDs only after confirmation |
| R-05 | Copy instance with ControlConnection only | no ElectricalConnection created; optional explicit control copy only; roles preserved |
| R-06 | Copy ProtectionDevice instance attached to panel/circuit | new instance UUID; no auto panel/circuit link; DRC flags unassigned; explicit assignment by Electrical service |
| R-07 | Copy whole group/duplicate `ElectroPro_Root` marker | conflict finding; no second root silently merged; quarantine/report |
| R-08 | Ambiguous duplicate (two domain matches/none) | no mutation; structured finding; user decision |
| R-09 | Undo/Redo after accepted reconciliation | geometry/attrs restored; no silent repeat; journal revision monotonic; redo restores |
| R-10 | Save/reopen and Save As after reconciliation | new UUIDs/records survive; old duplicate finding not resurrected; project_uuid policy per identity doc |
| R-11 | Retry same reconciliation command/request_id | idempotent replay; no new UUIDs generated twice |
| R-12 | 1000 duplicates performance | scan/plan/mutation time measured; no freeze; single operation; memory acceptable |
| R-13 | Native copy/paste on Windows and macOS | separate evidence per platform; do not use Windows result for macOS |

## 5. Owner decision recorded — 2026-12-27

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — ADR-021: APPROVED with mandatory fail-closed reconciliation.** Original objects retain their UUIDs; confirmed copies receive new UUIDs; copied instances receive new UUIDs for their Terminals; external `ElectricalConnection`/`ControlConnection` relationships are not automatically copied; internal connections may be preserved only when semantics/ownership are unambiguous and both endpoints belong to copied scope; ambiguous cases produce explicit reconciliation findings and enter quarantine where necessary; never silently rewrite identity based on assumptions, delete ambiguous relationships, assign ownership arbitrarily, or treat uncertain reconciliation as successful.

**Detection limitation:** Do not claim every native SketchUp Copy/Paste operation can be detected reliably. If available evidence cannot distinguish original from copy, preserve uncertainty rather than claim guaranteed duplicate detection. No new UUID namespace/cross-copy deduplication guarantees are invented. Compatibility preserved with ADR-017/Q-12/Q-17/ADR-022 identity semantics; no ADR-024 document present, so no ADR-024 decision changed; ADR-016/017/Q-24 unchanged.

**Remaining implementation and validation gates:** controlled native Copy/Paste tests; nested groups/component instances and repeated/nested copy operations; internal vs external connection handling; Undo/Redo; ambiguous identity reconciliation; Save/reopen and recovery; Windows/macOS compatibility; transactional single Operation/journal integration per ADR-019/OPEN-04. OPEN-09 remains OPEN pending these gates; formal ADR lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) is the only verified baseline, Windows 2024/2025/2026 and macOS remain UNVERIFIED.

## 6. Evidence classification

- VERIFIED: P-04 group copy attributes duplicate; scanner detects; P-09 automated clone detection; P-07 observers detect transaction events.
- PARTIALLY VERIFIED: P-09 native component copy/paste (run2 scan saw no duplicate; inconclusive); reconciliation execution not implemented/tested.
- UNVERIFIED: native ComponentInstance attribute copying on Windows/macOS, cross-model copy, behavior of `make_unique`/definition on copy, nested geometry copy, undo/redo of reconciliation.
- **Recorded 2026-12-27:** mandatory fail-closed reconciliation direction approved (see §5); implementation/validation gates remain UNVERIFIED above; no guaranteed native detection claim.

## 7. ADR

`proposed_adrs/ADR-021_proposal.md` — **UUID Reconciliation for Copy/Paste and External Duplication** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; approved direction 2026-12-27 — mandatory fail-closed reconciliation). ADR-016/ADR-017 remain unchanged; no automatic cross-creation of connections.
