# Phase 0.9 — Architecture Decisions & Prototype Closure

Дата: 2026-12-26; обновлено: 2026-12-27. Статус: **PHASE 0.9 — COMPLETED WITH BLOCKERS.** **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** recorded for ADR-019, ADR-020, ADR-021, ADR-022 and ADR-023; formal ADR lifecycles remain **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation/platform/performance gates remain. **OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27** recorded for **D-P1-01…D-P1-08** (temporary Windows-only development baseline, limited initial Phase 1 scope, M-01/M-03 evidence, read-only fail-closed policy, UNC deferral, `saved_at` deferral, OPEN-06 methodology approved/numeric budgets deferred, mandatory module gates); OPEN-03/05/06 remain unresolved for remaining validation/gates; OPEN-04/08/09/10/11 remain OPEN. Architectural/phase-scope approval is not implementation/validation evidence, formal ADR lifecycle acceptance or Phase 1 authorization; **Phase 1 has NOT started.**

Phase 0.9 не содержит production-реализации и не начинает Phase 1. Цель — преобразовать результаты Phase 0.7/0.8 в согласованный набор архитектурных решений, предложений и открытых вопросов для утверждения владельцем проекта.

## Состав

- `phase_0_9_validation_report.md` — итоговый отчёт Phase 0.9 (18 обязательных разделов, рекомендация о готовности Phase 1).
- `decision_matrix.md` — единая таблица OPEN-вопросов и решений (OPEN-01…OPEN-11).
- `OPEN-04_revision_strategy.md` — монотонная revision при Undo/Redo: варианты A/B/C, сравнение, рекомендуемый hybrid, API-факты и эксперименты.
- `OPEN-08_component_definition_versioning.md` — versioned ComponentDefinition на доменном уровне и SketchUp geometry sharing.
- `OPEN-09_uuid_reconciliation.md` — расследование P-04/P-09, reconciliation policy и алгоритм.
- `identity_and_project_uuid.md` — `project_uuid`, `model.guid`, `persistent_id`, `instance_path`, клонирование SKP.
- `OPEN-06_performance_budgets.md` — benchmark methodology, measured baseline, ограничения и процедура утверждения budgets.
- `xlsx_export_strategy.md` — анализ вариантов XLSX (pure OOXML, gem, native, CSV fallback) и рекомендация.
- `OPEN-01_cable_core_semantics.md` — сценарии CableCore и рекомендация отложить полную multi-circuit семантику.
- `OPEN-02_cable_installation_section_naming.md` — варианты имени и семантические различия.
- `phase_0_8_remaining_tests.md` — классификация оставшихся проверок P-01…P-12 (обязательность, блокировка Phase 1, среда).
- `proposed_adrs/ADR-019_proposal.md` … `ADR-023_proposal.md` — все пять ADR содержат записанное `OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27` (ADR-019 D019-01…D019-08; ADR-020 D2+G1; ADR-021 mandatory fail-closed reconciliation; ADR-022 D022-01…D022-06; ADR-023 CSV Always + Pure-Ruby OOXML XLSX); formal lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; статусы существующих ADR-001…ADR-018 не изменялись.
- `owner_review/OWNER_DECISION_SESSION.md` — consolidated Owner decision record 2026-12-27 for ADR-019/020/021/022/023 and Phase 1 entry decisions D-P1-01…D-P1-08, plus remaining unresolved gates/agenda.

## Важное

- ADR-001…ADR-018 не переписывались; ADR-015…ADR-018 остаются Accepted — Mandatory for v1.0; ADR-019/ADR-020/ADR-021/ADR-022/ADR-023: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** with formal lifecycle **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION** (not Implemented/Verified/Production-ready/Fully validated); ADR-019 D019-01…D019-08, ADR-020 D2+G1, ADR-021 mandatory fail-closed reconciliation, ADR-022 D022-01…D022-06 (D022-06 defers `storage_document_uuid`, not required Phase 1), ADR-023 CSV Always + Pure-Ruby OOXML XLSX; Q-17 baseline confirmed only, no namespace extension approved. **D-P1-01…D-P1-08 (`OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27`)** record the temporary Windows-only development baseline, limited initial Phase 1 scope (architecture/module design, loader/bootstrap, basic Domain entities, UI skeleton), M-01/P-01 + M-03/P-05 evidence requirements, read-only fail-closed destination policy, local-filesystems-only/UNC deferral, Q-25 unchanged/`saved_at` mechanism deferral, OPEN-06 methodology approved/numeric budgets deferred, and mandatory module gates with no implicit waivers. Phase 1 has NOT started; implementation/validation/platform/performance gates remain; OPEN-04/OPEN-08/OPEN-09/OPEN-10/OPEN-11 remain OPEN; OPEN-03/05/06 remain unresolved for remaining validation/gates; OPEN-01/02/07 deferred/pending triggers.
- Все существенные утверждения классифицированы как VERIFIED/PARTIALLY VERIFIED/UNVERIFIED/ASSUMPTION/RECOMMENDATION/OWNER DECISION REQUIRED/OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27; Windows 2027 (`27.0.267`, Ruby `3.4.9`) — единственный verified baseline, не считается подтверждением macOS или Windows 2024/2025/2026.
- Никакие изменения production-реализации, `ElectroPro.zip`, historical evidence и Phase 1 не выполнялись. Evidence boundary unchanged: только Windows x64 SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`; Windows 2024/2025/2026 и macOS остаются UNVERIFIED. Phase 1 has NOT started.
