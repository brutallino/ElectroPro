# ADR-012: Catalog Snapshots

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see data_model.md, Q-03/Q-20).
- Decision: Project instances retain snapshots of calculation/documentation-critical catalog properties.
- Rationale: Catalog updates must not silently change existing projects.
- Consequences: Explicit catalog upgrade workflow and snapshot versioning.
