# ADR-014: Testing and Compatibility

- Status: Proposed
- Consolidation: Phase 0.7; implementation contracts consolidated without changing Proposed status (see testing.md, Q-22; API risks remain Unverified until prototypes P-01–P-12).
- Decision: Separate pure Ruby unit tests from SketchUp integration and acceptance tests; validate supported versions on Windows/macOS.
- Rationale: Domain correctness can be tested quickly while API behavior is verified in host application.
- Consequences: Maintain version matrix and test fixtures.
