# ADR-004: UUID Identity

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see data_model.md).
- Context: SketchUp entities can be recreated, copied or deleted.
- Decision: Every logical project entity has a UUID; persistent_id is only a geometry locator.
- Rationale: Stable identity across rebuilds and serialization.
- Consequences: Validate references and provide recovery/rebuild flows.
