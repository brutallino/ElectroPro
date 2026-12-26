# ADR-006: SKP as Primary Store

- Status: Accepted as user requirement
- Decision: The open SKP model is the single authoritative source of current project state.
- Consequences: JSON snapshots never silently overwrite the model; import/restore requires revision checks.
- Consolidation (Phase 0.7): SKP authoritative even when JSON has a higher revision; automatic import of a newer JSON snapshot into SKP is forbidden and conflicts require user decision (Q-14, storage_spec.md).
