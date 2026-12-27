# ADR-021 (PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION): UUID Reconciliation for Copy/Paste and External Duplication

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Date: 2026-12-26 (proposal); Owner decision recorded 2026-12-27
- Related: ADR-004/ADR-008/ADR-016/ADR-017, Q-10/Q-11/Q-12/Q-24, INV-01/02/03/11–14/24/30/31; `geometry_spec.md` §2/§4
- Supporting analysis: `docs/validation/phase_0_9/OPEN-09_uuid_reconciliation.md`

## Context

P-04 Windows 2027 verified native copy/paste of Group `P04_Root` duplicated 1000 nested instance `entity_uuid` attributes (manual scan 2000 entities / 1000 duplicate groups; nested paths duplicated). P-09 manual component-instance copy/paste scan showed 1000 instances / 0 duplicates (no extra entity in scanned model), so native ComponentInstance copy semantics remain unverified. Automated P-09 clone detection passed; P-07 observers detect transactions. Copying geometry must not silently duplicate electrical/control connections.

## Original proposed decision (historical context; Owner decision recorded below)

1. **Detection read-only and deferred:** scan after open, after paste/duplicate transaction (observer queues; no mutation inside callback/operation), after import, on explicit validate/reconcile; compare against domain records/`geometry_refs`; project-scoped by `project_uuid`.
2. **Original:** only uniquely matching active domain record + geometry_ref/type/role is original; `persistent_id` order/creation index alone never decides; ambiguous → no mutation/finding.
3. **Copies:** on explicit user acceptance, generate new UUID v4 for copied domain entities recursively (including nested component instances); new domain records, new Terminal records (new UUIDs, same template/code) bound to new instance; original UUIDs unchanged; single SketchUp Operation; abort on error; no silent deletion.
4. **No automatic electrical/control duplication:** copied instance has no ElectricalConnection/ControlConnection by default; optional explicit `copy_with_electrical_connections` only after user confirmation with new UUIDs and circuit validation; never cross-create ElectricalConnection/ControlConnection; ProtectionDevice specialization may copy same new instance UUID without panel/circuit links; circuits/panel links require explicit ElectricalService commands.
5. **Subtree/root handling:** recursive nested copies; group containing `electropro_root` marker conflict is quarantined/reported, never silently merged/duplicated; geometry-only copies without user acceptance are reported/quarantined, not deleted.
6. **Transaction/Undo/Retry:** reconciliation command uses one SketchUp Operation, request_id/idempotency journal from OPEN-04, post-commit revision/updated_at/journal and manifest update outside Operation; Undo/Redo restores state and triggers re-scan; no automatic repeat mutation; retry with same request_id replays result.
7. **Save/Save As/Reopen:** persist accepted UUIDs/domain records/geometry refs; unresolved findings recorded in manifest/recovery metadata and surfaced on open; no auto JSON overwrite/import; Save As/identity policy per ADR-022.
8. **Errors:** structured codes (e.g. `UUID_RECONCILIATION_AMBIGUOUS`, `UUID_RECONCILIATION_REQUIRES_DECISION`, `UUID_RECONCILIATION_CONFLICT`) with details; recovery via explicit rescan/cancel/quarantine.

## Consequences

- Protects existing UUIDs and prevents silent electrical connection duplication; user confirms copies; adds UI/reconciliation service in future phases.
- Native ComponentInstance copy/paste behavior still requires controlled experiment on Windows 2027/macOS before claiming full coverage.
- Adds operation ids/journal integration via ADR-019; must test 1000 duplicates performance, Undo/Redo, copy between models, nested groups.

## Alternatives

- Auto-rewrite duplicates immediately: rejected (destructive, ambiguous originals, electrical link risks).
- Auto-copy all connections: rejected (causes duplicate electrical/control topology).
- Ignore duplicates: rejected (breaks INV-02/Q-24 and DRC).

## Owner decision recorded — 2026-12-27

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — Owner decision: APPROVED with mandatory fail-closed reconciliation.**

Mandatory architectural direction:
1. Original objects retain their UUIDs.
2. Confirmed copies receive new UUIDs.
3. Copied instances receive new UUIDs for their Terminals.
4. External `ElectricalConnection` and `ControlConnection` relationships are not automatically copied.
5. Internal connections may be preserved only when their semantics and ownership are unambiguous and both endpoints belong to the copied scope.
6. Ambiguous cases must produce explicit reconciliation findings and enter quarantine where necessary.
7. Never silently: rewrite identity based on assumptions; delete ambiguous relationships; assign ownership arbitrarily; treat uncertain reconciliation as successful.

**Detection limitation:** Do not claim that every native SketchUp Copy/Paste operation can be detected reliably. If available evidence cannot distinguish an original object from a copy, the system must preserve uncertainty rather than claim guaranteed duplicate detection. Do not invent new UUID namespace or cross-copy deduplication guarantees.

Compatibility preserved with ADR-017, Q-12, Q-17 and ADR-022 identity semantics (no ADR-024 document is present in the repository, so no ADR-024 decision is changed); Q-24/ADR-016/ADR-017 remain unchanged. Formal ADR lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; architectural approval is not implementation or validation completion.

**Remaining implementation and validation gates:** controlled native SketchUp Copy/Paste tests; nested groups and component instances; repeated and nested copy operations; internal versus external connection handling; Undo/Redo behavior; ambiguous identity reconciliation; Save/reopen and recovery behavior; Windows/macOS compatibility. Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) remains the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED. Phase 1 has NOT started.
