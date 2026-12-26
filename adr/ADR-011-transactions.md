# ADR-011: Transaction Boundary

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see api_contracts.md, storage_spec.md, Q-11/Q-15/Q-25).
- Decision: One user command owns one SketchUp operation; internal services join it.
- Rationale: Predictable Undo/Redo and rollback.
- Consequences: No nested start_operation calls in lower-level services.
