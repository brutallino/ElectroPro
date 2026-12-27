# ADR-020 (PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION): Immutable Versioned ComponentDefinition and SketchUp Geometry Mapping

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Date: 2026-12-26 (proposal); Owner decision recorded 2026-12-27
- Related: ADR-017 (Accepted), Q-03, Q-20, INV-09/INV-10, ADR-012; `data_model.md` §4; `geometry_spec.md`
- Supporting analysis: `docs/validation/phase_0_9/OPEN-08_component_definition_versioning.md`

## Context

P-09 Windows 2027 verified that in-place mutation of one shared `Sketchup::ComponentDefinition` changed geometry of all 200 referencing instances (entities 3→4) while instance snapshot attributes remained unchanged (snapshot 1). `make_unique` isolated a target instance and preserved UUID/snapshot; `purge_unused` removed orphan safely. ADR-017/Q-03/Q-20 already require catalog/definition changes not to silently change existing instances and separate ComponentDefinition/CatalogItem/ComponentInstance; they do not specify how immutable domain definitions map to shared SketchUp geometry.

## Original proposed decision (historical context; Owner decision recorded below)

1. **Domain Level:** `ComponentDefinition` becomes immutable once published. Each published version is a distinct domain record with its own `entity_uuid`, stable `definition_key` family key, monotonically increasing `definition_version`, and immutable fields (`terminal_templates`, `dimensions_mm`, `default_properties`, `geometry_asset`, `symbol_asset`, `properties`). Existing records become version 1 during migration without UUID rewrite. Editing/creating a catalog version creates a new record/version; existing instances keep pointing to their old `definition_uuid`. CatalogItem points to a specific definition version; updates do not mutate old records.
2. **Explicit upgrade only:** `ComponentInstance.definition_uuid` changes only via explicit command (e.g., `components.upgrade_definition`) for selected instances, validating terminal-template compatibility and required terminal/connection migration; runs in one SketchUp Operation, creates new revision, supports Undo/Redo; never automatic on catalog import.
3. **SketchUp Geometry Mapping:** one `Sketchup::ComponentDefinition` per domain definition version (G1), mapped via marker attributes (`domain_definition_uuid`, `domain_definition_key`, `domain_definition_version`, `geometry_asset_key`, optional geometry hash) and `geometry_refs`; do not rely on SketchUp definition names. New version creates a new SketchUp definition; old definitions/instances remain unchanged until explicit upgrade/cleanup.
4. **`make_unique`:** reserved for explicit instance-specific geometry overrides; instance-specific definition marked as such; domain upgrade must not silently overwrite custom geometry without user confirmation.
5. **Lifecycle:** old versions are deprecated/tombstoned via explicit policy; no physical purge of referenced definitions; controlled purge only when no active references and per Q-12 tombstone rules; geometry hash dedup (G4) may later reuse SketchUp definition for identical geometry across domain versions with explicit mapping/refcounts (optional optimization, not required for correctness).
6. **Copy/Paste/Nested/Undo:** reconcile copied definitions/instances by domain markers/UUID (OPEN-09); nested geometry is part of shared definition; in-place native edit detection requires reconciliation; definition creation/assignment occurs within command Operation. Experiments required on `ComponentInstance#definition=`, make_unique with terminals, undo/redo/purge, Windows 2027 + macOS before implementation.

## Consequences

- Existing ADR-017 semantics preserved; no combined Definition/CatalogItem/Instance entity; no automatic instance mutation.
- Prevents visual mutation from catalog updates; supports version history/migration; memory/SKP size grows per published geometry version, must manage retention/GC.
- Requires schema migration (version-1 existing definitions) and CatalogService/ComponentService/GeometryService changes in future Phase 1/2; tests for old projects, copy/paste, nested definitions, Undo/Redo.
- `make_unique` per instance is not default; avoids linear geometry duplication for 1000+ instances.

## Alternatives

- D1 mutable definition + snapshots: insufficient for geometry isolation.
- D3 family+version table: more normalized but heavier migration; not needed for v1.0.
- G2 make_unique per instance / G3 unique geometry: unacceptable scale/SKP cost for 1000+ instances.
- G4 geometry hash dedup: optional later optimization.

## Owner decision recorded — 2026-12-27

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — Owner decision: APPROVED — D2 + G1.**

Mandatory architectural direction:
1. Domain `ComponentDefinition` is immutable and versioned.
2. Each Domain `ComponentDefinition` version has a separate corresponding SketchUp `ComponentDefinition`.
3. `ComponentInstance` references a specific Definition version.
4. Updating a CatalogItem or ComponentDefinition must not automatically modify existing instances.
5. Upgrading an existing ComponentInstance to another Definition version requires an explicit user operation.
6. `make_unique` must be used when instance-specific geometry modification requires it.
7. Preserve ADR-017 identity semantics: UUID belongs to `ComponentInstance`; shared `ComponentDefinition` does not receive an instance UUID.
8. Preserve the distinction between domain Definition and SketchUp geometry representation.

No automatic migration or implicit upgrades of existing instances.

Formal ADR lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; this is architectural direction approval only, not implementation or validation completion. ADR-017/ADR-018 and approved Q semantics are unchanged.

**Remaining implementation and validation gates:** Definition version persistence and retrieval; instance-to-version reference integrity; explicit upgrade workflow; geometry/domain consistency; Undo/Redo behavior; Save/Save As/reopen behavior; migration and backward compatibility; performance and memory impact; Windows/macOS compatibility and required experiments E-020/E-021. Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) remains the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED. Phase 1 has NOT started.
