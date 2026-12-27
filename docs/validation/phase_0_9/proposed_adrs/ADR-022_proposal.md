# ADR-022 (Proposal): Project Identity and Geometry Reference Recovery

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (D022-01…D022-06 approved/deferred; formal ADR lifecycle remains Proposed/not formally Accepted; implementation/validation gates remain; Phase 1 not started)
- Date: 2026-12-26 (proposal); Owner decision recorded 2026-12-27 in `docs/validation/phase_0_9/owner_review/OWNER_DECISION_SESSION.md` and `owner_decision_checklist.md`
- Related: ADR-004/ADR-006/ADR-008, Q-10/Q-13/Q-14/Q-24, INV-01/02/30; `data_model.md` §2/§11; `geometry_spec.md` §2/§4
- Supporting analysis: `docs/validation/phase_0_9/identity_and_project_uuid.md`

## Context

Windows 2027 P-04 verified `model.guid` changed after reopen and Save As (`c2a0e202-…` → `92d574c4-…` → `6318a1c1-…`) and P-09 run2 Save As also changed it. `persistent_id` lookup 1000/1000 worked in 0.098 s and survived save/reopen/Save As/Undo; nested `instance_path` resolved. Copy/paste of `P04_Root` duplicated all 1000 UUID attributes. Normal Save, filesystem copy, backup restore, cross-version and macOS behavior remain unverified. Q-10 already defines `project_uuid`/`entity_uuid`/`persistent_id` separation; no change to domain semantics is proposed.

## Original proposed decision (historical context; Owner decisions recorded below)

1. **`project_uuid`** is the sole logical project identity; created once by ProjectService; stored in SKP `ElectroPro_Data` manifest and `ElectroPro_Root` attributes and in JSON `manifest.json`/records. Never derived from `model.guid`, path, or persistent_id. Save As continuation preserves `project_uuid`; explicit Fork/new logical project requires an explicit operation and a new `project_uuid` (recorded Owner decision D022-02); no silent rewrite of project UUIDs.
2. **`model.guid`** is diagnostic only (logs, conflict UI, optional GeometryReference.model_guid warning); never used as identity/sync key/project UUID; mismatch alone never invalidates geometry refs or triggers deletion.
3. **`persistent_id`/`instance_path`** remain geometric locators only; `GeometryReference` includes entity_uuid/type/role/model_guid(diagnostic)/persistent_id/instance_path/transform/geometry_version and is validated by UUID/type/role/project/root marker; lookup by persistent_id is fast but not identity.
4. **Clone/continuation detection (Owner-approved D022-03, 2026-12-27):** use project_uuid + SKP manifest content_hash/last_saved_revision + sidecar path/journal/model_guid diagnostics; same project_uuid in multiple files/tabs is a one-writer/conflict requiring explicit user decision (`SYNC_ERROR`/prompt), never auto-sync/merge/identity rewrite/lock stealing. **Owner decision D022-06: `storage_document_uuid` is deferred and not required for Phase 1**; without it, pure file copies lacking sidecar cannot be perfectly distinguished—show conservative conflict prompt, no auto detection claim, byte-identical copies may be indistinguishable. Future adoption requires separate Owner Approval.
5. **Recovery after geometry reference loss/change:** scan by UUID markers/root marker; match/update persistent_id/instance_path/transform; rebuild missing geometry projection from domain via explicit command; orphan/duplicate UUIDs follow ADR-021; never silently delete domain data/duplicates or choose copy by larger revision (Q-14). Missing/corrupt project_uuid → stop, offer explicit recovery from JSON snapshot/backup with backup/validation; no auto-import.
6. **Required experiments before claiming full support:** normal Save/guid, filesystem copy then open, backup `.skb` restore, cross-version open, Windows/macOS, single ComponentInstance copy/paste, multi-tab same project conflict, Save As journal/path behavior.

## Consequences

- Stable project identity independent of SketchUp model GUID; avoids false binding after Save As/reopen; recovery requires explicit commands and findings.
- **Owner decision D022-06 (2026-12-27):** `storage_document_uuid` is deferred and not required or approved for Phase 1; it is not active behavior. If separately adopted later (separate Owner approval), it would add operational metadata only; otherwise same-project multiple-file detection is conservative/prompt-based and no automatic detection of all copies/byte-identical copies is claimed.
- Requires ProjectService/StorageService/Geometry adapter validation and tests; no change to ADR-004 domain UUID separation.

## Alternatives

- Use `model.guid` as project identity: rejected (verified changes after reopen/Save As; not guaranteed).
- Use persistent_id as identity: rejected (Q-10/INV-01, geometry-locator only).
- Auto-merge same project_uuid files by larger revision: rejected (Q-14/Q-15; destructive risk).

## Owner decision recorded — 2026-12-27

**Owner approved all recommendations from the ADR-019 / ADR-022 / Q-17 Owner Decision Session (OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27):**

- **D022-01:** `project_uuid` is sole logical project identity; `model.guid` diagnostic; `persistent_id`/`instance_path` geometry locators only.
- **D022-02:** Save As continuation preserves `project_uuid`; explicit Fork/new logical project requires explicit operation and new `project_uuid`; no automatic identity rewrite/merge; Fork may remain disabled/deferred.
- **D022-03:** one-writer/conflict policy; no automatic merge/sync/import/lock stealing; local lock cannot coordinate independent copies across devices/disconnected storage.
- **D022-04:** explicit GeometryReference recovery/quarantine; no silent deletion; missing/corrupt project identity triggers explicit recovery, not automatic identity replacement.
- **D022-05:** backup-first; no automatic import/overwrite/merge; explicit restore creates new revision/Journal, never decreases revision.
- **D022-06:** **defer `storage_document_uuid`; not required for Phase 1**; no automatic detection claim. Future adoption requires separate Owner Approval.
- **Q-17 cross-record (2026-12-27):** baseline `(project_uuid, request_id)` only; no extension approved; copied projects without shared history fail closed on detected provenance/history ambiguity; no silent replay/execution/merge/identity rewrite/lock stealing; byte-identical copies may be indistinguishable; no automatic detection claim for all copied SKP/sidecars.

Formal ADR lifecycle remains Proposed/not formally Accepted; implementation and validation gates remain; no production code or Phase 1 started.
