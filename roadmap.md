# Roadmap

Версия: Phase 0.7 consolidated; обновлено 2026-12-27 (D-P1-01…D-P1-08 synchronized). Q-01–Q-25 имеют статус RESOLVED; ADR-015–ADR-018 — Accepted — Mandatory for v1.0. Статусы ADR-001…ADR-014 зафиксированы в `adr/` (не повышаются автоматически).

## Текущее состояние: документационная готовность ≠ техническая проверка

- **Phase 0 / 0.5** — архитектурный пакет и первичный аудит выполнены; риски SketchUp Ruby API зафиксированы (RISK-01…RISK-20), все остаются **Unverified**.
- **Phase 0.6** — архитектором приняты решения Q-01–Q-25 (RESOLVED).
- **Phase 0.7** — консолидация документации и повторный статический аудит (отчёт: `docs/validation/phase_0_7_validation_report.md`). Документационная согласованность достигнута; это не означает технической проверки API.
- **2026-12-27:** Phase 0.9 — **COMPLETED WITH BLOCKERS**. Owner-approved **D-P1-01…D-P1-08** (`OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27`, `docs/validation/phase_0_9/owner_review/OWNER_DECISION_SESSION.md` §B.8) define a temporary Windows-only development baseline (Windows x64 SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`; macOS remains target but UNVERIFIED; Windows 2024/2025/2026 UNVERIFIED), limited initial Phase 1 scope, evidence requirements and mandatory gates. **Phase 1 limited initial implementation unit in progress / not complete** under explicit Owner `execute` authorization within D-P1-02 scope; gated areas remain excluded and M-01/P-01 / M-03/P-05 remain not passed. Earlier Phase 0.7/0.8 prototype results remain evidence baseline; this is a temporary development scope restriction, not a permanent platform commitment.

## Phase 0 — Architecture and risk reduction (документационная часть)

Deliverables:
- architecture and component boundaries
- domain model and ER/UML diagrams
- storage and revision specification
- service/API contracts
- Ruby/JS bridge protocol
- geometry reference strategy
- ADR set
- testing strategy
- risk/prototype plan

Exit criteria:
- согласованы ключевые сущности и связи;
- ADR-015–ADR-018 имеют статус Accepted — Mandatory for v1.0;
- ER/UML и сервисные контракты отражают CableRun/ConduitRun/CableCore/CableInstallationSection, Terminal/Connections, Definition/CatalogItem/Instance/Device, ProtectionDevice/ElectricalPanel, пространственную иерархию c ZoneSpace;
- описаны transaction boundary, Undo/Redo, revision/timestamps, tombstones, idempotency и sync state machine;
- определены правила SKP/JSON conflict handling;
- Q-01–Q-25 отражены в документации.

Phase 0 не включает полноценный CableTool или коммерчески готовый UI.

## Gate before Phase 1 — SketchUp API Technical Validation (P-01…P-12)

Отдельный этап практической проверки рисков RISK-01…RISK-20. Базовая проверка выполнена на Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`; macOS и Windows SketchUp 2024/2025/2026 остаются UNVERIFIED. D-P1-01 (2026-12-27) устанавливает временную область разработки Windows-only и не меняет постоянные platform commitments; D-P1-02 ограничивает начальную область Phase 1; Phase 1 limited initial implementation unit is in progress / not complete, and gated areas/M-01/P-01/M-03/P-05 remain open.

Прототипы (детали и критерии — `docs/validation/prototype_plan.md`):
- P-01 Environment & Packaging Inventory
- P-02 AttributeDictionary Capacity, Types & Performance
- P-03 Transaction, Abort & Undo/Redo Semantics
- P-04 Identity, persistent_id & Copy/Save As
- P-05 JSON Snapshot, Canonical Hash, Conflict & Atomic Write
- P-06 Units, Placement & Wall Surface Geometry
- P-07 Geometry Projection, Rebuild & User-Edit Detection
- P-08 HtmlDialog Bridge Payload, Lifecycle & Concurrency
- P-09 Component Definition/Instance & Catalog Loading
- P-10 Performance Baseline / Synthetic Project
- P-11 XLSX/CSV Export Dependency & Format Validation (XLSX обязателен по Q-23)
- P-12 Localization & Formatting

Gate criteria (synchronized with Owner-approved D-P1-01…D-P1-08, 2026-12-27):
- критические/High риски подтверждены или имеют одобренный fallback для разрешённой области; открытые проверки и gates остаются явными (M-01/P-01 до loader/UI implementation sign-off; M-03/P-05 full restart до storage/sync implementation sign-off; D-P1-03; не считать passed до выполнения/ревью);
- методика benchmark и подход к reference environments утверждены 2026-12-27 (D-P1-07); representative workloads и repeatable measurements обязательны; численные performance-бюджеты отложены до сбора benchmark evidence; не изобретать бюджеты и не считать performance gates passed;
- итоги прототипов зафиксированы в `docs/validation/prototype_results/`;
- исключённые/gated области не реализуются до прохождения соответствующих gates (D-P1-02/D-P1-08, no implicit waivers): E-04/G-A2/G-B до Revision/Journal Service; G-C до Undo/Redo integration; P-07 до observer-based reconciliation; P-09 до catalog/component/copy/upgrade; G-D/G-E и применимые P-05/P-07/P-08/P-11 до production/platform-support claims;
- временная Windows-only development baseline D-P1-01 не является постоянным изменением platform commitments; macOS остаётся target platform, отдельная platform validation требуется до support claims;
- Phase 1 limited initial implementation unit is in progress / not complete under explicit Owner `execute` authorization; разрешённая ограниченная начальная область (D-P1-02: architecture/module design, loader/bootstrap, basic Domain entities, UI skeleton) не является unconditional authorization для остальной части Phase 1 или gated-областей; соблюдать gates и не начинать gated work.

## Phase 1 — Core MVP

**Owner-approved limited initial Phase 1 scope (D-P1-02, 2026-12-27):** architecture and module design; loader/bootstrap; basic Domain entities; UI skeleton.

**Excluded until respective gates pass (D-P1-08, no implicit waivers):** Revision/Journal/Undo-Redo; observer-based reconciliation; catalog/component copy/upgrade; export implementation and production compatibility claims. **Evidence before corresponding implementation sign-off (D-P1-03):** M-01/P-01 before loader/UI sign-off; M-03/P-05 full-restart before storage/sync sign-off; not passed until executed/reviewed. **Policies recorded 2026-12-27:** D-P1-04 read-only destination fail closed/never silently replace; D-P1-05 local filesystems only/UNC deferred; D-P1-06 Q-25 unchanged/`saved_at` mechanism deferred; D-P1-07 methodology/reference approach approved, numeric budgets deferred. **Phase 1 limited initial implementation unit is in progress / not complete; the remainder is not unconditionally authorized.** The Core MVP bullets below remain the roadmap target, not authorization for excluded/gated work.

- extension loader and bootstrap
- project metadata, revision/timestamps/tombstones, repository with manifest/chunks
- basic HtmlDialog and bridge with queue/idempotency/envelopes
- spatial hierarchy: Project/Building/Floor/Zone/Space/ZoneSpace
- catalog definitions/items and component instances (Device specialization, optional CatalogItem)
- placement of basic devices and Terminal creation from templates
- save/reopen, sync state machine, Undo/Redo

## Phase 2 — Routing and physical runs

- graph-based routes, nodes and segments
- orthogonal routing interaction (без Cable Routing Tool как production до готовности контрактов; реализация после Phase 1)
- mandatory CableRun, ConduitRun, CableCore and installation sections (ADR-015/Q-05/Q-06; не опционально)
- 2D route display and basic 3D representation
- geometry reconciliation and integrity checks

## Phase 3 — Electrical logic

- ElectricalPanel, Circuit, ProtectionDevice (functional specialization of ComponentInstance)
- PanelCircuitLink / CircuitProtectionLink; no duplicated panel_uuid/protection_ref in Circuit
- mandatory Terminal, ElectricalConnection, ControlConnection (ADR-016/Q-07/Q-09; не опционально)
- switch/light control relationships and multi-way switching via definitions/terminals/connections
- validation rules and DRC with active StandardsProfile

## Phase 4 — Calculations, documentation and export

- cable length with allowances; separate CableRun/ConduitRun calculations
- conduit and consumables calculation
- cable journal
- bills of materials
- CSV and XLSX export (multi-sheet, formatting, totals, groupings; sheets panels/protection devices/cables/conduits-cable channels/sockets-switches/luminaires/material summary)
- export module separated from domain model

## Phase 5 — Advanced workflows

- multi-building and commercial workflows
- advanced routing and collision handling
- catalog management/import/export
- standards profiles (versioned, extensible, Ukraine default; locale code `uk`)
- project comparison and controlled merge
- performance optimization based on measured budgets

## Immediate next steps

1. Использовать консолидированную документацию Phase 0.7, Phase 0.8 evidence и Owner-approved Phase 0.9 decisions (ADR-019…ADR-023, Q-17 baseline, D-P1-01…D-P1-08) как baseline.
2. Зафиксировать M-01/P-01 (UI/Extension Manager/restart/screenshots) до loader/UI implementation sign-off и M-03/P-05 (full SketchUp restart/sync state) до storage/sync implementation sign-off; не считать их passed до выполнения/ревью. Остальные проверки выполнять по D-P1-08 gates; Windows 2027 evidence baseline не заменяет macOS/Windows 2024/2025/2026 validation.
3. Использовать утверждённые benchmark methodology/reference-environment approach (D-P1-07); собрать representative/repeatable benchmark evidence; численные performance-бюджеты отложены до evidence; не изобретать бюджеты и не считать performance gates passed.
4. Phase 1 limited initial implementation unit is in progress / not complete under explicit Owner `execute` authorization; разрешённая ограниченная начальная область D-P1-02 выполнена как первый unit; gated implementations (Revision/Journal/Undo-Redo, observer-based reconciliation, catalog/component/copy/upgrade, export implementation/production compatibility claims) не начинать до соответствующих gates (D-P1-08).
5. Не переводить проект в завершённую Phase 1 и не начинать production implementation только на основании обновлённой документации или частичного выполнения условий; см. `docs/development_status.md` и `docs/validation/phase_1_manual_validation.md`.
