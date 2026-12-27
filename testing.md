# Testing Strategy

Версия: Phase 0.7 consolidated (Q-22, ADR-014 Proposed). Статусы рисков остаются Unverified до выполнения прототипов P-01…P-12 в SketchUp Pro 2024+.

## 1. Пять уровней тестирования

1. **Unit** — чистая Ruby domain/application логика без SketchUp.
   - UUID/identity/revision/timestamps/tombstones, module ownership/invariants;
   - CableRun/ConduitRun/sections/CableCore расчёты и разделение длин;
   - routing graph invariants; Circuit/Terminal/Connections validation;
   - ComponentDefinition/CatalogItem/Instance snapshots;
   - JSON canonical serialization/hash/conflict detection;
   - schema validation and migrations; localization key/pluralization resolution.
2. **Integration** — модули и Application Services (без/с минимальным SketchUp адаптером, где возможно).
   - service contracts, ownership boundaries, transaction coordinator with fake repository;
   - idempotency journal, mutation queue, sync state machine, error catalog;
   - export data generation (CSV/XLSX writers) и DRC engine;
   - DTO schemas/bridge validation without browser where possible.
3. **SketchUp API** — реальная среда SketchUp Pro 2024+:
   - AttributeDictionary read/write/chunking/limits/reopen;
   - geometry adapter, nested transforms, placement on wall/floor/ceiling;
   - route geometry/rebuild;
   - SketchUp Operation/abort/commit, Undo/Redo, revision/timestamps interaction;
   - persistent_id/instance_path recovery after save/reopen/Save As/copy-paste;
   - observers/user edits/reconciliation;
   - Save As/model copy/cloning SKP;
   - save/reopen, SKP↔JSON sync/atomic sidecar writes.
4. **Bridge** — Ruby↔JavaScript:
   - request/response/event envelopes, request_id, api_version;
   - validation errors, payload size/Unicode;
   - sequential mutation queue, idempotency/replay, in-flight/reject duplicate;
   - timeout/long-running progress/states;
   - dialog open/close/reopen cleanup.
5. **E2E** — пользовательские сценарии в SketchUp с UI:
   - create project/building/floors/zones/spaces and ZoneSpace;
   - catalog/definition/instance/terminal placement;
   - electrical panel/circuit/protection device and terminal-level connections;
   - route/nodes/segments and cable/conduit/cable cores/installation sections/containment;
   - save SKP, close/reopen, verify UUIDs/records/geometry refs;
   - undo/redo each command and verify data/geometry/revision/timestamps consistency;
   - JSON export/import/conflict scenarios;
   - DRC findings/recalculation;
   - cable journal/BOM, CSV/XLSX sheets (`panels`, `protection devices`, `cables`, `conduits/cable channels`, `sockets/switches`, `luminaires`, `material summary`).

Unit tests without SketchUp **не подтверждают** корректность непроверенного SketchUp API.

## 2. SketchUp API test harness requirements

- Отдельный harness для запуска integration/API/bridge/E2E тестов внутри реального SketchUp Pro (расширение-тест-раннер/командный запуск), с сохранением логов и артефактов.
- Ruby unit tests запускаются обычным Ruby (вне SketchUp) там, где код не зависит от SketchUp API.
- Harness фиксирует версию SketchUp, версию встроенного Ruby, CEF/HtmlDialog, ОС, дату и параметры синтетических фикстур.
- Наличие/поведение API проверяется feature detection; все предположения из `docs/validation/sketchup_api_risks.md` подтверждаются прототипами P-01…P-12 до production-реализации.
- Для observer/Undo/redo/fixture cleanup harness должен изолировать тестовые модели и восстанавливать рабочее окружение.

## 3. Fixtures и test projects

- Синтетические проекты разного масштаба: малый дом (100 устройств, 300 сегментов), большой дом (1000 устройств, 3000 сегментов), небольшой коммерческий объект (5000 устройств, 15000 сегментов).
- Версионируемые `.skp` фикстуры (или воспроизводимые генераторы) для save/reopen, Save As, copy/paste, nested instance_path, corrupted geometry refs, legacy schema versions.
- JSON fixtures: canonical snapshots, tombstones, conflict revisions/hashes, incompatible schema_version, corrupted/partial files.
- Bridge fixtures: payloads разного размера/Unicode, duplicate request_id, timeout scenarios.
- Fixtures не должны содержать персональные данные; изменения фикстур фиксируются в репозитории.

## 4. Compatibility matrix и CI

Целевая матрица (platform commitments не изменены):
- Windows: SketchUp Pro 2024 (minimum) и актуальная поддерживаемая версия.
- macOS: SketchUp Pro 2024 (minimum) и актуальная поддерживаемая версия.
- Фиксировать конкретные версии SketchUp/Ruby/CEF в отчётах о тестировании.

**Временная область разработки (D-P1-01, 2026-12-27):** Owner-approved `OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27` устанавливает temporary development baseline: Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`. macOS остаётся target platform, но **UNVERIFIED**; Windows SketchUp 2024/2025/2026 также **UNVERIFIED**. Нет compatibility/production-support claims для unverified platforms; отдельная platform validation требуется до support claims. Это temporary development scope restriction, не permanent platform-commitment change; D-P1-08 module/production/platform gates сохраняются. **Phase 1 has NOT started; эти decisions не являются unconditional Phase 1 authorization.**

CI:
- static analysis/lint/архитектурные проверки зависимостей (для Ruby/JS);
- unit tests;
- доступные integration tests;
- bridge tests — где доступен запуск CEF/HtmlDialog;
- SketchUp API/E2E tests — через реальную среду SketchUp Pro (локальный/специальный runner; недоступность среды в обычном CI не должна маскироваться как passed);
- публикация результатов и сравнение с прототипами.

## 5. Release gates (Q-22 / ADR-014)

- Нет потери логических записей после save/reopen.
- Undo/Redo согласованы для всех поддерживаемых команд (данные + геометрия + revision/timestamps).
- JSON import не перезаписывает более новую/конфликтную ревизию без явного решения; sync state корректен.
- Idempotency/queue: повтор request_id не создаёт дубль; timeout не отменяет Ruby operation незаметно.
- Нет необработанных Ruby exceptions в стандартных сценариях; ошибки соответствуют каталогу.
- Все locale keys/placeholders/plural forms присутствуют для ru/uk/en.
- Critical/High риски SketchUp API подтверждены прототипами или имеют принятый fallback.
- Выполнены критические API/bridge/E2E тесты на Windows и macOS для claimed platforms; unit tests не считаются доказательством SketchUp API. Temporary Windows-only development baseline D-P1-01 не отменяет macOS/Windows 2024/2025/2026 validation до production/platform-support claims; M-01/P-01 и M-03/P-05 required before corresponding implementation sign-offs (D-P1-03), не считать passed без выполнения/ревью.

**Performance methodology/budgets (D-P1-07, 2026-12-27):** методика бенчмарков и подход к reference environments утверждены 2026-12-27; representative workloads и repeatable measurements обязательны. Численные performance-бюджеты отложены до сбора benchmark evidence (включая ≥5 repeats, external RSS/memory, environment capture и reference-platform data); не изобретать numeric budgets и не считать performance gates passed. До утверждения бюджетов по evidence performance-критерии остаются not verified; отложенные численные бюджеты не отменяют methodology и production/release gates.

## 6. Связь рисков RISK-01…RISK-20 с прототипами

| Риск | Область | Прототип(ы) | Статус |
|---|---|---|---|
| RISK-01 | AttributeDictionary limits/performance | P-02, P-10 | Unverified |
| RISK-02 | AttributeDictionary types/Unicode/Float | P-02 | Unverified |
| RISK-03 | Operation/abort/nested operations | P-03 | Unverified |
| RISK-04 | Undo/Redo attrs/geometry/revision detection | P-03, P-07 | Unverified |
| RISK-05 | persistent_id after reopen/Save As/copy/Undo | P-04 | Unverified |
| RISK-06 | duplicate UUID on copy/paste, model.guid | P-04 | Unverified |
| RISK-07 | units/conversion/tolerance | P-06 | Unverified |
| RISK-08 | placement/raycast/nested transforms | P-06, P-09 | Unverified |
| RISK-09 | route/3D geometry build/performance | P-07, P-10 | Unverified |
| RISK-10 | observers/user edits/reconciliation | P-07 | Unverified |
| RISK-11 | file I/O paths/atomic rename Win/mac | P-05 | Unverified |
| RISK-12 | external JSON vs Undo/abort/partial write | P-05 | Unverified |
| RISK-13 | JSON parse/generate/hash performance | P-05, P-10 | Unverified |
| RISK-14 | HtmlDialog payload/Unicode/async/lifecycle | P-08 | Unverified |
| RISK-15 | HtmlDialog concurrency/progress/timeout | P-08 | Unverified |
| RISK-16 | ComponentDefinition catalog loading/purge/nesting | P-09 | Unverified |
| RISK-17 | save/saved_at observers/reopen | P-04, P-05 | Unverified |
| RISK-18 | Ruby/CEF/stdlib/XLSX packaging | P-01, P-11 | Unverified |
| RISK-19 | large project performance/indexing | P-10 | Unverified |
| RISK-20 | localization fonts/formatting/Undo labels | P-01, P-08, P-12 | Unverified |

Все риски сохраняют статус **Unverified**; документация не является доказательством их устранения.
