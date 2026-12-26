# ADR-016: Terminal-Level Connectivity

- Status: Accepted — Mandatory for v1.0
- Consolidation (Phase 0.7 / Q-07, Q-09): Terminal, ElectricalConnection (physical electrical link) and ControlConnection (logical control) remain separate; multiway/intermediate switching is modeled via ComponentDefinition/Terminal/links, not separate switch-type entities; circuit membership is via Terminal + ElectricalConnection.
- Context: Device-to-device links are too coarse for multi-gang, two-way and intermediate switching.
- Decision: Introduce Terminal plus ElectricalConnection and ControlConnection.
- Rationale: Represents electrical topology and control intent separately.
- Consequences: Catalog definitions need terminal templates; UI needs terminal-aware connection workflows.


## Approval
Утверждено пользователем как обязательное архитектурное решение ElectroPro SketchUp v1.0. Реализация должна соответствовать этому ADR.
