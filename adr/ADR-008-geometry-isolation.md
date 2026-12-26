# ADR-008: Geometry Isolation

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see geometry_spec.md, Q-24).
- Decision: Keep ElectroPro geometry in a dedicated root group and treat it as a projection of domain records.
- Rationale: Protect the user's architectural model and allow geometry rebuild.
- Consequences: Geometry references must be validated and repairable.
