# ADR-009: Ruby/JavaScript Bridge

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see bridge_spec.md, Q-16/Q-17).
- Decision: HtmlDialog communicates through versioned JSON-compatible request/response envelopes.
- Rationale: Clear boundary and testable UI.
- Consequences: Async handling, validation, request IDs and lifecycle cleanup are required.
