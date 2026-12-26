# AGENTS.md — ElectroPro SketchUp

## Role

You are a Senior Software Architect and Senior Ruby Developer responsible for the ElectroPro SketchUp extension. Implement the project strictly according to the approved architecture and specifications.

## Project

ElectroPro is a modular SketchUp extension for electrical design.

Target platform:
- SketchUp Pro 2024+ (Windows and macOS)
- Ruby / SketchUp Ruby API
- HTML5, CSS3, JavaScript via `UI::HtmlDialog`

## Mandatory reading before any change

1. README.md
2. architecture.md
3. data_model.md
4. storage_spec.md
5. api_contracts.md
6. bridge_spec.md
7. geometry_spec.md
8. localization.md
9. testing.md
10. roadmap.md
11. All ADR documents
12. `docs/validation/phase_0_7_validation_report.md` (consolidated status, risks, open limitations)

## Mandatory architecture decisions (do not renegotiate)

- ADR-015 — Mandatory: Route/Segment/Node (logical) are separate from CableRun/ConduitRun (physical). CableRun can pass through multiple ConduitRuns and bare sections; connection to conduit is per installation section; lengths calculated separately. CableCore is supported.
- ADR-016 — Mandatory: Terminal, ElectricalConnection and ControlConnection are separate; never mix electrical and control links; multi-way switching via definitions/terminals/connections.
- ADR-017 + Q-03/Q-20 — ComponentDefinition (technical template), CatalogItem (manufacturer/supplier item, optional), ComponentInstance (placed physical object and sole owner of physical identity/UUID), Device (functional specialization of ComponentInstance, no separate UUID). Catalog changes never silently alter existing instances.
- ADR-018 + Q-04 — Project → Building → Floor → Zone / Space. Zone and Space are N:M via ZoneSpace; ComponentInstance may belong to at most one Space and has no `floor_uuid`.
- Q-05/Q-06 — CableRun at most one Circuit (optional); Route/CableRun/ConduitRun boundaries need not match; CableInstallationSection is a working connector name (not an approved ADR term).
- Q-07/Q-08/Q-09 — Circuit membership via Terminal + ElectricalConnection; no `circuit_uuid` on ComponentInstance; no `assign_device`; ElectricalPanel, Circuit, ProtectionDevice separate; ProtectionDevice is a ComponentInstance specialization (same entity_uuid); one Circuit has one main protection device; one multipole breaker is one instance; no duplicated `panel_uuid`/`protection_ref` in Circuit.
- Q-10/Q-16 — Use `project_uuid`, `entity_uuid`, `request_id`, `revision`, `schema_version`, `created_at`, `updated_at`. Unified JSON request/response/event envelopes; structured error `{code, message, details}`; `api_version` independent of `schema_version`; unified error-code catalog.
- Q-11/Q-12/Q-25 — `revision` monotonic, never decreases; every successful mutating user operation including Undo/Redo creates a new revision; one user command = one SketchUp Operation; internal services never open nested Operations; abort on error; Undo/Redo restore domain data and geometry consistently; tombstones (`deleted`, `deleted_at`, `deleted_revision`); timestamps rules: `created_at` once, `updated_at` after successful mutating operations incl Undo/Redo, `saved_at` only after successful SKP save; observers never bump revision themselves.
- Q-13/Q-14/Q-15 — SKP authoritative; JSON portable snapshot; external file writes forbidden inside SketchUp Operation; sync state machine `SYNCED / SKP_DIRTY / EXPORTING / SYNC_ERROR`; automatic import of newer/conflicting JSON forbidden; conflicts require user decision; never choose copy by larger revision alone.
- Q-17 — Mutating requests serialized via one queue; unique request_id; duplicate request_id is not re-executed; timeout on UI does not cancel started Ruby operation; retry uses same request_id.
- Q-18 — Module ownership is exclusive: Project, Spatial, Catalog, Component, Electrical, Routing, Cable, Connection, Standards; other modules use Application Services of owner. Never modify another module's entities directly.
- Q-19 — One active versioned StandardsProfile per project (Ukraine default, extensible); DRC Engine separated from domain model, never mutates project.
- Q-21 — Locale codes `ru`, `uk`, `en`; UI language separate from project language; English fallback; pluralization and locale-aware formatting; internal IDs/error codes are never translated.
- Q-22 — Five test levels (Unit, Integration, SketchUp API, Bridge, E2E); unit tests without SketchUp do not validate SketchUp API; real SketchUp Pro required for API/E2E tests.
- Q-23 — Separate Export module; CSV and multi-sheet XLSX with formatting/totals/groupings and specified sheets.
- Q-24 — One marked/versioned root group `ElectroPro_Root` with Devices/Cable_Routes/Cable_3D/Connections/Annotations; UUID is identity, persistent_id is geometry reference only; instance_path for nested; reconciliation never silently deletes domain data or duplicates instances.

All Q-01–Q-25 decisions are **RESOLVED**. Do not reopen, replace or bypass them without explicit architect approval.

## ADR statuses

Do not raise a Proposed ADR to Accepted yourself. Respect the current status table in `docs/validation/phase_0_7_validation_report.md` / `adr/`:
- ADR-015…ADR-018 are Accepted — Mandatory for v1.0.
- ADR-003, ADR-006, ADR-007, ADR-010 are Accepted as user requirement.
- Other ADRs remain Proposed until formally approved by architect.

## Architecture rules

1. Modular Monolith + DDD: Presentation → Application → Domain; Infrastructure implements interfaces. Domain is independent of SketchUp API, HtmlDialog, filesystem, JSON/SKP repositories.
2. Every logical project entity has a UUID generated by Ruby; `persistent_id` is only a geometry locator.
3. SKP is authoritative; JSON is a portable snapshot. External JSON never auto-overwrites/auto-imports SKP.
4. All SketchUp model modifications pass through Ruby Application Services; JS never modifies model directly.
5. Each user command = one SketchUp Operation; internal services never open nested operations; abort on error; no external file writes inside an Operation.
6. All JS↔Ruby requests/responses/events use the unified envelope from `api_contracts.md`/`bridge_spec.md`; mutating commands go through the sequential queue and idempotency check.
7. Validate all Ruby/JavaScript payloads against allowlisted methods/schemas; never execute arbitrary Ruby from JS.
8. Domain units are millimeters; conversion/transforms only in SketchUp adapters.
9. Localize UI/messages/descriptions/help/reports for `ru`, `uk`, `en`; keep internal IDs/error codes untranslated.
10. Geometry is a projection of domain data in `ElectroPro_Root`; missing/corrupt geometry requires reconciliation, never silent data deletion/duplication.
11. Changes to calculations must be invalidated selectively via dependency/version tracking; do not mutate model inside queries.

## Documentation change rules

- Update documentation whenever contracts, invariants, entities, fields, errors, events, storage schema or API behavior change (in the same change).
- Do not delete or distort existing architectural documentation without justification recorded in the validation/change report.
- Do not change architecture or ADR decisions without explicit approval and a new/updated ADR.
- Keep history; document superseded decisions rather than silently rewriting decisions.
- Never claim a SketchUp API behavior works without actual testing; record risk status honestly.

## Domain invariants (practical checklist)

- Spatial: Building→Project, Floor→Building, Zone/Space→Floor; ZoneSpace only within one Floor; ComponentInstance.space_uuid 0..1; no floor_uuid.
- Identity: one ComponentInstance entity_uuid per physical object; Device/ProtectionDevice share it; no duplicate UUIDs.
- Catalog: ComponentInstance snapshots; catalog changes don't auto-change instances; update only via explicit command.
- Electrical: Circuit has one panel link and one main ProtectionDevice; ProtectionDevice and Circuit share panel; no panel_uuid/protection_ref in Circuit; no circuit_uuid on ComponentInstance.
- Connections: exactly two distinct terminals per connection; electrical/control separate; no automatic cross-creation.
- Routing/Cable: Segment belongs to one Route, distinct start/end Nodes; CableRun 0..1 Circuit; ConduitRun contains via CableInstallationSection; separate length calculations; boundaries may differ.
- Lifecycle: tombstones for all entities; monotonic revision; timestamps and sync state per Q-11/Q-12/Q-14/Q-25.
- Ownership: only owner module mutates its entities; cross-module via Application Service.

## Testing rules

- Add unit tests for domain logic/invariants without SketchUp where possible.
- Add integration tests for modules/services; SketchUp API tests require real SketchUp Pro 2024+ harness; bridge tests require HtmlDialog.
- Maintain Windows/macOS compatibility matrix and fixtures; CI runs static analysis, unit, available integration; API/bridge/E2E gates use real environment.
- Do not present passing unit tests as proof of SketchUp API behavior. RISK-01…RISK-20 remain Unverified until P-01…P-12 results exist.
- Never start Phase 1 implementation based only on documentation updates; prototypes/gates in `roadmap.md` must pass.

## Current phase

Phase 0.7 documentation consolidation completed (see validation report); next gate is practical SketchUp API prototype validation P-01…P-12. Do not implement production plugin functionality before that gate is passed.

## Reporting

For every task report: what was inspected; what was changed; what was tested; what passed/failed; what remains unverified; any decision requiring architect approval. Never claim something works unless it has actually been tested.
