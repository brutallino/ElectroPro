# ADR-017: Component Definition and Instance

- Status: Accepted — Mandatory for v1.0
- Consolidation (Phase 0.7 / Q-03, Q-20): ComponentDefinition is a technical template; CatalogItem is a manufacturer/supplier item; ComponentInstance owns physical identity/UUID and may be placed without CatalogItem; Device is a functional specialization of ComponentInstance (no separate UUID); catalog changes never mutate existing instances automatically; Sketchup::ComponentDefinition is only the geometric representation.
- Context: Reusable library components are not the same as placed project objects.
- Decision: Separate ComponentDefinition from ComponentInstance.
- Rationale: A single definition can have many placed instances, each with unique location and identity.
- Consequences: Catalog and placement model require stable definition IDs and instance UUIDs.


## Approval
Утверждено пользователем как обязательное архитектурное решение ElectroPro SketchUp v1.0. Реализация должна соответствовать этому ADR.
