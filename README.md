# ElectroPro SketchUp — Phase 0.7 (Consolidated Baseline)

Архитектурный пакет для подготовки разработки ElectroPro SketchUp v1.0. Документация консолидирована по решениям архитектора **Q-01–Q-25 (RESOLVED)** и статусам ADR; см. отчёт `docs/validation/phase_0_7_validation_report.md`.

## Назначение

Зафиксировать архитектуру, доменную модель, контракты, хранение данных, Ruby/JavaScript bridge, геометрический слой, тестирование и план реализации до начала разработки пользовательских инструментов.

## Статус решений

- **Зафиксировано пользователем:** SketchUp Pro 2024+ (Windows/macOS), Ruby + SketchUp Ruby API, `UI::HtmlDialog`, локализация `ru` / `uk` / `en`, метрическая система, нормативный профиль Украины по умолчанию, residential-first с поддержкой commercial, модульный расширяемый продукт, hybrid storage с SKP как авторитетным источником истины и JSON как переносимым snapshot.
- **Q-01–Q-25:** все решения имеют статус **RESOLVED** и обязательны для реализации; текст решений и их отражение в документах приведены в `docs/validation/phase_0_7_validation_report.md`.
- **ADR-015–ADR-018:** статус **Accepted — Mandatory for v1.0** (разделение Route/CableRun/ConduitRun; Terminal и раздельные ElectricalConnection/ControlConnection; ComponentDefinition/CatalogItem/ComponentInstance; пространственная иерархия Project → Building → Floor → Zone/Space).
- **ADR-001–ADR-014:** статусы зафиксированы в `adr/` (ADR-003, ADR-006, ADR-007, ADR-010 — Accepted as user requirement; остальные — Proposed). Повышение статуса Proposed-ADR выполняется только архитектором.

## Ключевые архитектурные ограничения

- SKP — авторитетный источник истины; JSON — переносимый snapshot. Автоматический импорт более нового/конфликтного JSON запрещён.
- Все изменения модели проходят через Ruby Application Services и одну SketchUp Operation на пользовательскую команду; внешние файловые операции внутри Operation запрещены.
- Удаление доменных сущностей выполняется через tombstones; UUID сохраняется.
- Модульное владение сущностями исключительное; межмодульные изменения — только через Application Services владельца.
- Геометрия изолирована в маркированной/версионированной группе `ElectroPro_Root`; UUID — доменная идентичность, `persistent_id` — только ссылка на геометрию.

## Состав пакета

- `architecture.md` — архитектура, слои, модули-владельцы, зависимости.
- `data_model.md` — доменная модель, поля, связи, инварианты, tombstone/timestamps.
- `storage_spec.md` — SKP/JSON хранение, manifest/index/chunks, canonical hash, миграции, sync state machine, Undo/Redo.
- `api_contracts.md` — Application Services, единый envelope, ошибки, идемпотентность, очередь, DRC, Export.
- `bridge_spec.md` — протокол Ruby ↔ JavaScript (request/response/event).
- `geometry_spec.md` — `ElectroPro_Root`, геометрические ссылки, reconciliation, Undo/Redo.
- `localization.md` — локализация `ru`/`uk`/`en`, плюрализация и форматирование.
- `testing.md` — пять уровней тестов, harness, фикстуры, CI, release gates, карта рисков.
- `roadmap.md` — этапы, gate прототипов P-01…P-12 и критерии выхода.
- `uml/` — Mermaid-диаграммы (ER, component, bridge sequence).
- `adr/` — Architecture Decision Records.
- `docs/validation/` — отчёты Phase 0.5 (сохранены как история) и Phase 0.7; реестр рисков SketchUp API (`RISK-01…RISK-20` — все **Unverified**).

## Главный принцип

Документационная согласованность не равна технической проверке SketchUp API. До начала Phase 1 необходимо выполнить прототипы P-01…P-12 в реальной среде SketchUp Pro 2024+ (Windows/macOS) и закрыть/принять fallback для критических рисков.
