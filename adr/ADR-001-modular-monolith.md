# ADR-001: Modular Monolith

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see architecture.md).
- Context: SketchUp extension is deployed and executed as one plugin.
- Options: Modular monolith; microservices; plugin-per-domain.
- Decision: Use a modular monolith with explicit module boundaries.
- Rationale: Low deployment complexity, shared in-process model, easier transactions and debugging.
- Consequences: Enforce dependency rules and public contracts; avoid cross-module internal coupling.
