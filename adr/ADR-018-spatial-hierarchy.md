# ADR-018: Spatial Hierarchy

- Status: Accepted — Mandatory for v1.0
- Context: Residential and commercial projects may include multiple buildings, floors and zones.
- Decision: Use `Project → Building → Floor → Zone / Space` as extensible spatial hierarchy: Building belongs to Project, Floor to Building, Zone and Space to Floor; Zone and Space relate N:M via `ZoneSpace`.
- Rationale: Avoids assumptions that one project equals one building or one floor.
- Consequences: Additional project setup and import/export relationships.
- Consolidation (Phase 0.7 / Q-04): hierarchy is `Project → Building → Floor → Zone / Space`; Building belongs to Project, Floor to Building, Zone and Space to Floor. Zone and Space are not merged; they relate N:M via `ZoneSpace` within one Floor. `ComponentInstance` may belong to at most one Space and has no `floor_uuid`.


## Approval
Утверждено пользователем как обязательное архитектурное решение ElectroPro SketchUp v1.0. Реализация должна соответствовать этому ADR.
