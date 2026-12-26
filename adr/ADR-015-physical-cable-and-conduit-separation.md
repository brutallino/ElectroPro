# ADR-015: Separate CableRun and ConduitRun

- Status: Accepted — Mandatory for v1.0
- Context: A conduit may contain multiple cables; cable and conduit quantities differ.
- Decision: Model physical CableRun and ConduitRun separately from logical Route/Segment.
- Rationale: Correct material takeoff and more realistic installation modeling.
- Consequences: More entities and relationships; routing and calculation contracts must distinguish logical route from physical containment.
- Consolidation (Phase 0.7 / Q-05, Q-06): CableRun may cross multiple ConduitRuns and unenclosed sections; ConduitRun may contain multiple CableRuns; boundaries need not match; containment is determined per installation section (`CableInstallationSection` is a working name, not a separately approved ADR term); CableRun/ConduitRun lengths are calculated separately; CableCore architecture supports cores of different circuits with assignment details still open; CableRun belongs to at most one Circuit (optional).


## Approval
Утверждено пользователем как обязательное архитектурное решение ElectroPro SketchUp v1.0. Реализация должна соответствовать этому ADR.
