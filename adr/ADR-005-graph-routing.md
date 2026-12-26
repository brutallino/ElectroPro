# ADR-005: Graph-Based Routing

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see data_model.md, Routing module).
- Context: Routes require branches, junctions, segments and material calculations.
- Decision: Model routes as graph structures with Nodes and Segments.
- Rationale: Supports branching, topology validation and incremental recalculation.
- Consequences: Routing UI must create/edit graph topology safely.
