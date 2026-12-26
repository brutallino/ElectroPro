# Roadmap

Версия: Phase 0.7 consolidated. Q-01–Q-25 имеют статус RESOLVED; ADR-015–ADR-018 — Accepted — Mandatory for v1.0. Статусы ADR-001…ADR-014 зафиксированы в `adr/` (не повышаются автоматически).

## Текущее состояние: документационная готовность ≠ техническая проверка

- **Phase 0 / 0.5** — архитектурный пакет и первичный аудит выполнены; риски SketchUp Ruby API зафиксированы (RISK-01…RISK-20), все остаются **Unverified**.
- **Phase 0.6** — архитектором приняты решения Q-01–Q-25 (RESOLVED).
- **Phase 0.7** — консолидация документации и повторный статический аудит (отчёт: `docs/validation/phase_0_7_validation_report.md`). Документационная согласованность достигнута; это не означает технической проверки API.
- **Следующий обязательный этап — выполнение прототипов P-01…P-12** в SketchUp Pro 2024+ (Windows/macOS) до начала Phase 1. Прототипы вынесены в отдельный этап проверки SketchUp API и не входят в production-реализацию.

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

Отдельный этап практической проверки рисков RISK-01…RISK-20. Выполняется в реальной среде SketchUp Pro 2024+ (Windows/macOS); до завершения критических прототипов Phase 1 не начинается.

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

Gate criteria:
- все критические/High риски подтверждены или имеют одобренный fallback;
- определены и согласованы численные performance/release бюджеты;
- итоги прототипов зафиксированы в `docs/validation/prototype_results/`;
- только после этого — старт Phase 1.

## Phase 1 — Core MVP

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

1. Использовать консолидированную документацию Phase 0.7 как baseline.
2. Выполнить прототипы P-01…P-12 в SketchUp Pro 2024+ на Windows/macOS; зафиксировать результаты и обновить риски только по фактическим данным.
3. Получить/подтвердить оставшиеся технические ограничения и численные бюджеты.
4. Только после прохождения Gate before Phase 1 создавать repository skeleton, loader и первые user-facing workflows.
5. Не переводить проект в Phase 1 только на основании обновлённой документации.
