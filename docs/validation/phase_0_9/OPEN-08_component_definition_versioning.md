# OPEN-08 — Immutable ComponentDefinition / Catalog Update Semantics

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (ADR-020: APPROVED — D2 + G1; formal ADR lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; OPEN-08 remains OPEN pending implementation/validation gates; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Priority: **High**
- Phase: 0.9 architecture analysis
- Related requirements: ADR-017 (Accepted), Q-03, Q-20, INV-09, INV-10, ADR-012 Propagation; `data_model.md` §4/§11; `geometry_spec.md` §1–5
- Do not modify ADR-017 or ADR-018 in this phase; propose new ADR-020.

## 1. Confirmed evidence and unaffected decisions

### VERIFIED (Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`, run2 P-09, 2026-12-26)
- 5 `ComponentDefinition` records and 1 000 `ComponentInstance` records were created (960 direct + 20 assembly groups × 2 nested); all 1 000 instances had unique UUIDs; definitions carried no project UUID attributes (`P-09_components/20261226T210205Z_x64-mswin64_140/result.json`).
- In-place mutation of one shared `Sketchup::ComponentDefinition` (added an edge, changed definition attribute/name) produced `definition_geometry_count 3 → 4`; **all 200 shared instances saw the mutated geometry** (`shared_instances_before/after = 200/200`, `all_shared_instances_see_mutated_definition_geometry=true`).
- Instance `catalog_version_snapshot` and `catalog_name_snapshot` did **not** change automatically (`snapshot_version_before/after_automatic_mutation=1`); an explicit command changed snapshot attributes only on the selected instance.
- `make_unique` created a separate definition for the target (`..._probe#1`), preserved target UUID/snapshot/transform origin delta 0.0, and left the sibling sharing the original definition.
- `purge_unused` removed an orphan definition (`orphan_removed=true`) without breaking used links (`broken_instance_links=0`).
- Save As/reopen and nested transforms (40 checks each, max error 0.0) passed.
- Manual copy/paste of a component instance in run2 left 1000 instances / 0 duplicate groups in `manual_copy_paste_scan.json`; this does not demonstrate native component-instance attribute copying (see OPEN-09).

### PARTIALLY VERIFIED / UNVERIFIED
- Behavior of `Sketchup::ComponentInstance#definition=` on an instance with existing terminals/snapshot: `definition=` exists in official Ruby API docs (ruby.sketchup.com/Sketchup/ComponentInstance.html, accessed 2026-12-26), but was not tested in P-09 with domain terminals/connections.
- Edit of nested geometry inside a shared SketchUp definition, copy/paste between models, and behavior on macOS/SketchUp 2024: UNVERIFIED.
- Catalog update workflow at domain level does not exist yet (Phase 0.9 only; no production code).

### Preserved decisions (not renegotiated)
- ADR-017/Q-03/Q-20: ComponentDefinition = technical template, CatalogItem = manufacturer/supplier item (optional), ComponentInstance = placed physical object and sole owner of `entity_uuid`; Device is a specialization of ComponentInstance with no separate UUID; catalog changes never silently change existing instances; `Sketchup::ComponentDefinition` is geometry representation, not electrical identity.
- Existing instances reference a `definition_uuid` and retain `catalog_snapshot` (`definition_version`, `catalog_item_version`, `captured_at`, `critical_properties`).
- No silent migration or automatic update of existing ComponentInstance allowed.

## 2. Problem decomposition

The P-09 finding combines two distinct identities that must not be mixed:

1. **Domain definition versioning:** what is the identity of a technical template when its electrical/technical/terminal properties change, and how do existing instances retain their old semantics?
2. **SketchUp geometry sharing:** how are `Sketchup::ComponentDefinition` geometry objects mapped to domain definitions so that a catalog/definition update cannot visually mutate existing placed instances?

Domain identity (`ComponentDefinition.entity_uuid`, `definition_key`, `definition_version`) and SketchUp geometry identity (`Sketchup::ComponentDefinition` object, `persistent_id`, definition name) are separate namespaces. Neither should be derived from the other.

## 3. Level 1 — Domain Definition Versioning

### 3.1 Options

#### D1. Mutable definition + snapshot per instance (status quo / minimal)
- Keep one `ComponentDefinition.entity_uuid` and mutate fields/version in place; each `ComponentInstance.catalog_snapshot` freezes critical properties at placement/update.
- Pros: simplest schema; no new definition records; existing projects unaffected.
- Cons: `definition_uuid` points to a changing template; old instances cannot reliably reconstruct old terminal templates/dimensions/geometry asset from domain alone; if SketchUp geometry shares one definition, geometry still changes (cannot satisfy isolation alone); audit/history only via snapshots.
- Verdict: **insufficient for the architectural requirement** that catalog/definition updates must not silently change existing instances; only usable as legacy compatibility view.

#### D2. Immutable versioned `ComponentDefinition` records (recommended)
- Every published version is a distinct immutable domain record:
  - `entity_uuid` identifies the specific version record;
  - `definition_key` identifies the technical template family;
  - `definition_version` integer monotonically increasing within the family;
  - fields (`terminal_templates`, `dimensions_mm`, `default_properties`, `geometry_asset`, `symbol_asset`, `properties`) are immutable once published; editing creates a new record with a new `entity_uuid` (and next `definition_version`, same `definition_key`).
- `ComponentInstance.definition_uuid` always points to one exact version record; `catalog_snapshot.definition_version` is consistent with that record.
- Existing instances remain on their old `definition_uuid` indefinitely until an explicit `components.upgrade_definition` (or `catalog.update_instance_definition`) command updates selected instances.
- Upgrade command creates new snapshot/target reference, validates terminal-template compatibility, updates geometry reference via version mapping, runs in one SketchUp Operation, creates a new revision, and allows undo/redo. It is **not** automatic on catalog import.
- Old versions remain as active or deprecated/tombstoned metadata records; do not delete while referenced by active instances or before explicit migration. Deprecation marks `deprecated_at`/properties; purge only explicit command and only when no active references (same tombstone rules as Q-12).
- CatalogItem references a specific `ComponentDefinition` version record (`component_definition_uuid`); updating a CatalogItem creates a new CatalogItem version or points to a new definition version; it does not mutate old definition record or instances.
- Migration of old projects: existing ComponentDefinition records are treated as version 1; no UUID change for existing projects; new updates create new version records; `definition_key` may be backfilled deterministically (e.g., existing key or derived stable key) as explicit migration.
- Compatibility: ADR-017 remains valid; `ComponentDefinition` is still technical template; versioned record is still a ComponentDefinition; no domain entity merge/split changed.

#### D3. Composite family + version table (`definition_family_uuid` + `version_uuid`)
- Separate DefinitionFamily and DefinitionVersion records; instance references `definition_version_uuid` (or `definition_uuid` plus `definition_version` composite). More normalized and allows family-level metadata, but adds a new entity type (`DefinitionFamily`) and more references/migrations; not required for v1.0 if D2 uses `definition_key` as family key. Can be considered future refactor if family-level catalog metadata/queries become complex.
- Verdict: **not preferred for v1.0**; D2 achieves version isolation with minimal schema change (reuse existing ComponentDefinition record fields `entity_uuid`/`definition_key`/`definition_version`).

### 3.2 Domain comparison

| Criterion | D1 Mutable + snapshots | D2 Immutable versioned records | D3 Family + version table |
|---|---|---|---|
| Isolation of existing instances | Partial (metadata only) | Full for domain references | Full |
| Schema/migration cost | Low | Medium (new version records; existing records version 1) | High (new entity/migrations) |
| History/audit | Snapshot only | Full immutable version records | Full |
| Terminal template compatibility | Ambiguous | Explicit via target definition version | Explicit |
| Catalog update | Must mutate old record or rely on snapshots | Creates new version; explicit upgrade | Creates new version |
| Old project compatibility | Easy | Easy with version-1 mapping | More migration work |
| Query/performance | Cheap | Index by `definition_key`/`definition_uuid`; sufficient | Extra joins |
| Undo/Redo | Simple | New version creation + explicit upgrade command | More entities to transactionally manage |

## 4. Level 2 — SketchUp Geometry Sharing

### 4.1 Options

#### G1. One SketchUp ComponentDefinition per domain definition version (recommended)
- Maintain an explicit mapping table/attributes: domain `definition_uuid`/`definition_key`/`definition_version` ↔ SketchUp `ComponentDefinition` object (marker `domain_definition_uuid`, `domain_definition_version`, `geometry_asset_key`, `geometry_hash`), not relying on SketchUp definition name alone.
- Creating/updating a domain definition version creates a new `Sketchup::ComponentDefinition` with new name/definition; old SketchUp definition retained while old instances exist. New instances of the new version use the new definition; old instances continue referencing old definition (visual isolation).
- Geometry can still be shared among all instances of the same domain version (memory-efficient), while different versions are isolated.
- `make_unique` is reserved for instance-specific geometry overrides (e.g., user-edit or custom cutout); it creates an instance-specific SketchUp definition with marker `instance_specific=true`, referenced by geometry_ref; domain upgrade can replace it only with explicit user decision/confirmation (do not destroy custom geometry).
- Copy/paste: SketchUp may share or clone the SketchUp definition; reconcile by domain attributes/markers; if clone has no marker/unknown definition, quarantine/reconcile; never infer domain identity from SketchUp definition name. Applying domain attributes on copy is handled by OPEN-09 reconciliation.
- Nested geometry: nested groups/instances are part of definition geometry; editing nested geometry in shared definition affects all instances of that version by SketchUp design, so production modifications must create a new definition version; user in-place edits detected by reconciliation/observation and reported, not silently overwritten.
- Save/Load: definitions are persisted in SKP with marker attributes; on reopen map by marker attributes/UUID; `geometry_refs` validates definition linkage; missing definitions rebuilt from domain asset or quarantined.
- Undo/Redo: creating a definition version/instance and changing `definition=` happen inside one SketchUp Operation; undo restores previous definition link/geometry; new definitions created in an undone operation may remain as unused definitions until purge (test required).

#### G2. `make_unique` per instance / per upgrade (copy geometry per instance)
- Guarantees isolation and easy per-instance edits, but for 1 000+ instances duplicates geometry in SKP; memory/SKP size grows linearly, save/open slower, purge more complex; catalog version upgrade becomes thousands of definitions; P-09 shows 1000 instances/413 KB with shared definitions; duplicating 1000 definitions would inflate file and may hit scaling limits (not measured in P-10 for this scenario).
- Verdict: not recommended as default; only fallback for legacy/migration or when a user explicitly detaches an instance.

#### G3. Instance-specific unique geometry embedded per instance (no shared definitions)
- Duplicates geometry and violates efficient SketchUp component usage and `geometry_isolation`; not recommended; loses shared-definition benefits and catalog semantics.

#### G4. Geometry deduplication by geometry hash with version mapping (optional refinement of G1)
- G1 plus a geometry cache: if two definition versions have identical geometry asset/hash, they may reuse one SketchUp definition while domain versions remain distinct; mapping ref-counted; reduces duplication when only electrical metadata changes. Optional optimization; adds mapping complexity; only if measurements show benefit.
- Verdict: optional future optimization, not required for correctness.

### 4.2 Geometry comparison

| Criterion | G1 version→SketchUp definition | G2 make_unique per instance | G3 unique geometry/instance | G4 G1+hash dedup |
|---|---|---|---|---|
| Visual isolation on version update | Yes | Yes | Yes | Yes (domain versions distinct) |
| Geometry sharing | Yes within version | No | No | Yes across versions |
| Memory/SKP size | Good | Worst for many instances | Worst | Best |
| Save/Load | Good; definitions persisted | Many definitions, larger/slower | Worst | Good |
| Copy/Paste | Definition sharing/cloning must be reconciled by marker | Simple but bloats | Simple/bloat | Same as G1 |
| Undo/Redo | One operation; definition creation cleanup needed | Per-instance ops heavier | Heavy | Same as G1 |
| Catalog update | New SketchUp definition per version | Many copies | Many copies | Optional dedup |
| Instance-specific edits | `make_unique` explicit | Native | Native | Explicit |
| Complexity | Medium | Low per instance, high scale | Low semantics, high scale cost | High mapping |

## 5. Owner-approved strategy — D2 + G1 (2026-12-27)

**D2 + G1:** Immutable versioned domain `ComponentDefinition` records (new `entity_uuid` per published version, stable `definition_key`, monotonically increasing `definition_version`; existing records become version 1) with **one SketchUp `ComponentDefinition` per domain definition version** mapped explicitly by marker attributes and `geometry_refs`; `make_unique` only for explicit instance-specific geometry; new version publication creates a new SketchUp definition; existing instances stay attached to old version and visual geometry until an explicit migration/upgrade command updates selected instances; CatalogItem updates create/point to new version; old versions are deprecated/tombstoned only by explicit controlled purge; geometry hash dedup optional later.

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — APPROVED — D2 + G1:** Domain `ComponentDefinition` is immutable/versioned; each domain version has a separate corresponding SketchUp `ComponentDefinition`; `ComponentInstance` references a specific Definition version; catalog/definition updates never modify existing instances automatically; upgrading requires explicit user operation; `make_unique` when instance-specific geometry modification requires it; ADR-017 identity semantics preserved (UUID belongs to `ComponentInstance`; shared ComponentDefinition has no instance UUID); domain Definition and SketchUp geometry representation remain distinct; no automatic migration or implicit upgrades.

**Remaining implementation and validation gates:** Definition version persistence/retrieval; instance-to-version reference integrity; explicit upgrade workflow; geometry/domain consistency; Undo/Redo; Save/Save As/reopen; migration/backward compatibility; performance/memory impact; experiments above and macOS/Windows 2024–2026 UNVERIFIED; Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) is the only verified baseline; OPEN-08 remains OPEN pending these gates. Details of version identity/deprecation/retention/purge/geometry restore remain implementation/validation gates unless explicitly specified in the Owner direction.

## 6. Implementation impact

- **Memory/performance:** D2/G1 shares geometry within a version; extra domain version records are negligible; optional dedup avoids duplicate SketchUp definitions when only metadata changes. No production implementation now.
- **Save/Load:** marker attributes on SketchUp definitions and `geometry_refs` mapping; validate on load; 1000-instance benchmark baseline from P-10/P-09 available; test unknown/cloned definitions.
- **Copy/Paste:** reconcile domain marker/UUID (OPEN-09); preserve definition version reference; native copy of definition may or may not carry attributes (P-04 verified group copy copied attrs; P-09 component instance copy manual evidence inconclusive — test required).
- **Undo/Redo:** version creation/upgrade and definition link changes occur inside the command Operation; avoid orphan definitions invariants; test create+undo+redo/purge.
- **Catalog:** CatalogItem versioning pinned to definition version; catalog update command creates new versions; no auto-change to instances.
- **Existing projects:** migration treats existing definitions as version 1 with no UUID rewrite; no data loss; future migration tests.
- **Terminal templates:** upgrading an instance whose terminal-template set changed requires explicit validation/migration (terminal UUIDs/codes, connections); default upgrade must not orphan terminals/connections.

## 7. Open experiments / remaining risks

- Verify `ComponentInstance#definition=` and `make_unique` in one Operation with existing Terminal/snapshot/geometry references on Windows 2027 and macOS; P-09 tested `make_unique` without domain terminals/connections and without definition assignment.
- Verify whether creating a new `Sketchup::ComponentDefinition` and switching selected instances preserves `persistent_id`/geometry refs, and behavior on Undo/Redo and purge.
- Verify nested-instance behavior and `Save As`/copy/paste with multiple definition versions.
- Risk: unbounded growth of SketchUp definitions if versions are never purged; needs retention/GC policy.
- Risk: user native edits to shared definition geometry affect all instances of that version; observers/reconciliation must detect and prompt; native-tool test is in P-07 remaining tests.
- Risk: copy/paste of component instances may share the SketchUp definition across source/copy; if copied instance gets a new domain UUID, both may share old geometry version until explicit upgrade; expected and safe, but must be recorded in `geometry_refs`.

## 8. ADR

`proposed_adrs/ADR-020_proposal.md` — **Immutable Versioned ComponentDefinition and Geometry Mapping** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; approved direction 2026-12-27 — D2 + G1; implementation/validation gates remain). ADR-017 and ADR-018 remain unchanged.
