# Phase 0.7 Validation Report — Documentation Consolidation & Re-Audit

Дата: 2026-12-26  
Ветка: `init_commit` (базовый коммит `790a9c6`)  
Статус Phase 0.7: **PHASE 0.7 — COMPLETED WITH BLOCKERS**  
(документационная консолидация и статический re-audit завершены; блокеры Phase 1 — непроверенные SketchUp API риски и открытые технические вопросы)

## A. Executive Summary

Выполнена консолидация архитектурной документации ElectroPro SketchUp по решениям архитектора **Q-01–Q-25 (RESOLVED)** и точным статусам **ADR-001…ADR-018**. Все обязательные решения отражены в `architecture.md`, `data_model.md`, `storage_spec.md`, `api_contracts.md`, `bridge_spec.md`, `geometry_spec.md`, `localization.md`, `testing.md`, `roadmap.md`, `README.md`, `AGENTS.md`, ADR и UML-диаграммах.

Основные результаты:
- ADR-015–ADR-018 имеют статус **Accepted — Mandatory for v1.0**; ADR-003/006/007/010 — **Accepted as user requirement**; остальные ADR-001…014 остались **Proposed** (ни один Proposed не повышен).
- Устранены ключевые противоречия Phase 0.5: разделены `ComponentDefinition` / `CatalogItem` / `ComponentInstance` / `Device` / `ProtectionDevice`; закреплена пространственная иерархия `Project → Building → Floor → Zone / Space` с `ZoneSpace` N:M; разведены логические `Route/Segment/Node` и физические `CableRun/ConduitRun`; введены `CableCore` и участки прокладки; закреплена терминальная связность через `Terminal + ElectricalConnection/ControlConnection`; убраны `circuit_uuid` с `ComponentInstance`, `panel_uuid`/`protection_ref` с `Circuit` и `assign_device`.
- Зафиксированы единые идентификаторы/envelope (`project_uuid`, `entity_uuid`, `request_id`, `revision`, `schema_version`, timestamps), монотонная ревизия, одна SketchUp Operation на команду, tombstones, sync state machine `SYNCED / SKP_DIRTY / EXPORTING / SYNC_ERROR`, запрет внешних файловых операций внутри Operation, идемпотентность и очередь мутаций.
- Обновлены все три UML-диаграммы; добавлено правило владения модулями (Q-18), согласованность `ProtectionDevice` как специализации `ComponentInstance` без второго UUID.
- Phase 0.5 отчёты в `docs/validation/` сохранены как исторические документы; архив `ElectroPro.zip` не изменялся (SHA-256 `2cc38a792dfedd67b13c3336e44ba46d67f2ce4c564c208c50632d298572a6f9`).

Границы проверки:
- Выполнен только **статический** аудит документации; исходный код плагина не создавался, Phase 1 Core MVP не начинался.
- В среде нет SketchUp Pro 2024+, поэтому прототипы P-01…P-12 не запускались. Все **RISK-01…RISK-20 остаются Unverified**.

## B. ADR Status Table

| ADR | Файл | Статус | Примечание |
|---|---|---|---|
| ADR-001 | `adr/ADR-001-modular-monolith.md` | Proposed | Не повышался; контракты консолидированы |
| ADR-002 | `adr/ADR-002-domain-driven-design.md` | Proposed | Не повышался |
| ADR-003 | `adr/ADR-003-hybrid-storage.md` | Accepted as user requirement | Консолидированы Q-13–Q-15/Q-25 |
| ADR-004 | `adr/ADR-004-uuid-identity.md` | Proposed | Не повышался |
| ADR-005 | `adr/ADR-005-graph-routing.md` | Proposed | Не повышался |
| ADR-006 | `adr/ADR-006-skp-primary.md` | Accepted as user requirement | SKP авторитетен даже при большей revision JSON |
| ADR-007 | `adr/ADR-007-json-exchange.md` | Accepted as user requirement | Snapshot split, canonical JSON, atomic write |
| ADR-008 | `adr/ADR-008-geometry-isolation.md` | Proposed | Не повышался |
| ADR-009 | `adr/ADR-009-ruby-js-bridge.md` | Proposed | Не повышался |
| ADR-010 | `adr/ADR-010-localization.md` | Accepted as user requirement | Канонические locale-коды `ru`, `uk`, `en` |
| ADR-011 | `adr/ADR-011-transactions.md` | Proposed | Не повышался |
| ADR-012 | `adr/ADR-012-catalog-snapshots.md` | Proposed | Не повышался |
| ADR-013 | `adr/ADR-013-standards-profiles.md` | Proposed | Не повышался |
| ADR-014 | `adr/ADR-014-testing-compatibility.md` | Proposed | Не повышался; риски Unverified |
| ADR-015 | `adr/ADR-015-physical-cable-and-conduit-separation.md` | **Accepted — Mandatory for v1.0** | Route/CableRun/ConduitRun разделены; Q-05/Q-06 |
| ADR-016 | `adr/ADR-016-terminal-level-connectivity.md` | **Accepted — Mandatory for v1.0** | Terminal/ElectricalConnection/ControlConnection |
| ADR-017 | `adr/ADR-017-definition-instance-separation.md` | **Accepted — Mandatory for v1.0** | Definition/CatalogItem/Instance/Device |
| ADR-018 | `adr/ADR-018-spatial-hierarchy.md` | **Accepted — Mandatory for v1.0** | Project→Building→Floor→Zone/Space; ZoneSpace |

Итого: Proposed — 10; Accepted as user requirement — 4; Accepted — Mandatory for v1.0 — 4. Повышение Proposed-ADR без решения архитектора запрещено.

## C. Q-01–Q-25 Compliance Table

Все решения Q-01–Q-25 имеют статус **RESOLVED** и являются обязательными.

| ID | Решение (кратко) | Где реализовано в документации |
|---|---|---|
| Q-01 | Точные статусы ADR-001…ADR-014; Proposed не повышаются | `adr/*`, `README.md`, `AGENTS.md`, таблица §B |
| Q-02 | ADR-015…018 обязательны для v1.0; убраны условные `if approved` | `adr/ADR-015…018`, `roadmap.md` (Phase 2/3), `architecture.md` §3 |
| Q-03 | `ComponentDefinition` — технический шаблон; `CatalogItem` — позиция поставщика; `ComponentInstance` — единственная физическая идентичность; `Device` — специализация без UUID; терминалы по шаблонам; размещение без CatalogItem; каталог не мутирует экземпляры | `data_model.md` §4, `architecture.md` §3, `api_contracts.md` CatalogService/ComponentService, `uml/entity_relationships.md` |
| Q-04 | `Project → Building → Floor → Zone / Space`; Building→Project, Floor→Building, Zone/Space→Floor; Zone↔Space N:M через `ZoneSpace`; ComponentInstance 0..1 Space; нет `floor_uuid` | `data_model.md` §3, `adr/ADR-018`, `architecture.md` §3, `uml/entity_relationships.md` |
| Q-05 | Route/Segment/Node отдельно от CableRun/ConduitRun; кабель проходит через несколько оболочек и открытые участки; оболочка содержит несколько кабелей; границы не совпадают; связь на участке установки (`CableInstallationSection` — рабочее имя); раздельные расчёты длин | `data_model.md` §6–7, `architecture.md` §3, `api_contracts.md` RoutingService/CableService, `adr/ADR-015`, `geometry_spec.md` §5 |
| Q-06 | Circuit 1→N CableRun; CableRun 0..1 Circuit (опционально); Route↔CableRun через участки; Route переиспользуется несколькими CableRun; архитектурная поддержка `CableCore` для разных цепей; детали назначения жил TBD | `data_model.md` §6–7, `api_contracts.md` CableService, `architecture.md` §3, OPEN-01 |
| Q-07 | Членство в цепи через Terminal + ElectricalConnection; нет `circuit_uuid` на ComponentInstance; нет `CircuitService.assign_device`; связи принадлежат специализированным сервисам | `data_model.md` §4–5, `architecture.md` §3, `api_contracts.md` §4/ElectricalService/ConnectionService |
| Q-08 | ElectricalPanel, Circuit, ProtectionDevice раздельны; щит 1→N цепей; у цепи один основной аппарат защиты; многополюсный автомат — один экземпляр; ProtectionDevice — специализация ComponentInstance без второго UUID; явные link-сущности; нет дублей `panel_uuid`/`protection_ref` в Circuit | `data_model.md` §4–5/§7/§8, `api_contracts.md` ElectricalService, `uml/entity_relationships.md` |
| Q-09 | Terminal, ElectricalConnection (физическая связь), ControlConnection (логическое управление) раздельны; проходные/перекрёстные/многопостовые схемы через Definition/Terminal/связи, не отдельные типы выключателей | `data_model.md` §4–5, `adr/ADR-016`, `api_contracts.md` ConnectionService |
| Q-10 | Идентификаторы/envelope: `project_uuid`, `entity_uuid`, `request_id`, `revision`, `schema_version`, `created_at`, `updated_at`; UUID генерируется Ruby и стабилен; `persistent_id` — геометрия; единый JSON envelope с `request_id`; структурированные ошибки; разделение проектных/доменных/API полей | `data_model.md` §2/§11/INV-32, `api_contracts.md` §1–3, `bridge_spec.md` §1–2 |
| Q-11 | `revision` монотонно растёт; каждая успешная изменяющая операция и Undo/Redo создают новую ревизию; одна команда = одна SketchUp Operation; нет вложенных operations; abort при ошибке; согласованные Undo/Redo данных и геометрии; SKP авторитетен; внешний JSON не откатывается автоматически; механизм обнаружения требует проверки API | `data_model.md` §2/INV-26–29, `storage_spec.md` §4–5, `api_contracts.md` §6, `geometry_spec.md` §6, `uml/bridge_sequence.md` |
| Q-12 | Tombstones для всех доменных сущностей (`deleted`, `deleted_at`, `deleted_revision`); UUID сохраняется; sync не воскрешает удалённое старым JSON; физический purge только контролируемо; Undo удаления восстанавливает сущность и создаёт новую ревизию | `data_model.md` §2/INV-03,28,31, `storage_spec.md` §4, `api_contracts.md` |
| Q-13 | JSON — переносимый snapshot, не источник истины; SKP авторитетен; `schema_version`; единая логическая структура, физически `manifest.json` + доменные файлы/chunks; metadata включает `project_uuid`, `revision`, `schema_version`, `content_hash`, timestamp; atomic temp→validation→rename; несовместимая схема запрещает перезапись; явные миграции с backup/recovery | `storage_spec.md` §1–3/§7, `adr/ADR-003/006/007`, `api_contracts.md` StorageService |
| Q-14 | Sync state machine `SYNCED`, `SKP_DIRTY`, `EXPORTING`, `SYNC_ERROR`; SKP авторитетен; SKP новее → предложить экспорт; JSON новее → автоимпорт запрещён; разные `project_uuid` — разные проекты; конфликт revision/content_hash требует решения пользователя; нельзя выбирать только по большей revision; сбой экспорта не меняет SKP и не оставляет частичный JSON; sync state восстанавливается после перезапуска | `storage_spec.md` §6, `architecture.md` §7, `api_contracts.md` StorageService, `testing.md` §1/5 |
| Q-15 | Внешние файловые операции запрещены внутри SketchUp Operation; Operation меняет только геометрию/атрибуты/внутренние данные модели; внешняя persistence после Operation; ошибка внешней записи → `SKP_DIRTY` или `SYNC_ERROR`; повтор sync не повторяет пользовательскую команду | `api_contracts.md` §6, `storage_spec.md` §5/§6, `architecture.md` §5–6, `uml/bridge_sequence.md` |
| Q-16 | Три типа сообщений: request/response/event; Request `{request_id, method, payload}`; Response с тем же `request_id`, `success`, `data` или structured error; Error `{code, message, details}`; Event `{name, payload}`; API version независима от `schema_version`; единый каталог ошибок; JS не мутирует модель; все мутации через Ruby Application Services; events только уведомляют UI | `api_contracts.md` §1–3, `bridge_spec.md` §1–4/§6–7, `architecture.md` §5 |
| Q-17 | Уникальный `request_id` для каждой мутирующей команды; повтор не выполняется; единая последовательная очередь мутаций; read-запросы параллельно только без конфликтов; состояния долгих операций `pending`/`running`/`completed`/`failed`; UI timeout не отменяет начатую Ruby Operation; retry использует прежний `request_id` | `bridge_spec.md` §4–5, `api_contracts.md` §6–7, `uml/bridge_sequence.md` |
| Q-18 | Каждая доменная сущность принадлежит ровно одному модулю; владелец отвечает за CRUD и инварианты; чужие сущности не мутируются напрямую; владельцы: Project→Project; Spatial→Building/Floor/Zone/Space/ZoneSpace; Catalog→ComponentDefinition/CatalogItem; Component→ComponentInstance/Terminal; Electrical→Circuit/ProtectionDevice/ElectricalPanel (+links); Routing→Route/Segment/Node; Cable→CableRun/CableCore/ConduitRun/CableInstallationSection; Connection→ElectricalConnection/ControlConnection; Standards→StandardsProfile; согласованность ProtectionDevice как специализации ComponentInstance | `architecture.md` §4–5, `data_model.md` §8, `api_contracts.md` §4, `uml/component_diagram.md` |
| Q-19 | Один активный версионируемый StandardsProfile у проекта; Украина по умолчанию + расширяемые профили; DRC Engine отделён от доменной модели; DRC никогда не меняет проект; findings содержат `rule_code`, `severity`, `description`, ссылки на сущности; DRC пересчитывается после изменений проекта | `data_model.md` §5, `api_contracts.md` StandardsService/DRCService/ProjectService, `architecture.md` §4, `adr/ADR-013` |
| Q-20 | Каталог отделён от проектных экземпляров и имеет собственную версию; Definition/CatalogItem/Instance раздельны; обновление каталога не меняет существующие экземпляры автоматически; `Sketchup::ComponentDefinition` — только геометрия; пользовательские компоненты без производителя/CatalogItem поддержаны; импорт/экспорт каталога | `data_model.md` §4, `architecture.md` §3–4, `api_contracts.md` CatalogService, `adr/ADR-017`, `storage_spec.md` manifest `catalog_version` |
| Q-21 | Locale-коды `ru`, `uk`, `en`; язык UI отделён от языка проекта; внутренние IDs/error codes не переводятся; переводятся UI, сообщения, описания, help; форматирование чисел/дат/единиц зависит от locale; плюрализация поддержана; English fallback | `localization.md` §1–6, `api_contracts.md` LocalizationService, `adr/ADR-010`, `testing.md` |
| Q-22 | Пять уровней тестов: Unit, Integration, SketchUp API, Bridge, E2E; Ruby unit-тесты без SketchUp где возможно; отдельный SketchUp API harness; test projects/fixtures; Windows/macOS; CI static analysis + unit + available integration; unit-тесты не доказывают непроверенный SketchUp API; критические тесты — release gates; часть тестов требует реальный SketchUp Pro | `testing.md` §1–6, `adr/ADR-014`, `roadmap.md` Gate P-01…P-12 |
| Q-23 | CSV и XLSX; отдельный Export Module; XLSX: несколько листов, форматирование, итоги, группировки; листы panels, protection devices, cables, conduits/cable channels, sockets/switches, luminaires, material summary; CSV — переносимый табличный экспорт | `api_contracts.md` ExportService, `architecture.md` §4, `roadmap.md` Phase 4, `testing.md` §1/5 |
| Q-24 | Одна маркированная/версионированная корневая группа `ElectroPro_Root`; структура Devices, Cable_Routes, Cable_3D, Connections, Annotations; UUID — доменная идентичность; `persistent_id` — только геометрическая ссылка; учитывается `instance_path`; ручные правки не уничтожают доменные данные молча; reconciliation при отсутствующей/повреждённой/несогласованной геометрии; запрещены молчаливые дубликаты и удаление доменных записей | `geometry_spec.md` §1–7, `data_model.md` §11, `architecture.md` §7, `adr/ADR-008`, `testing.md` |
| Q-25 | `created_at` один раз при создании; `updated_at` после каждой успешной изменяющей пользовательской операции, включая Undo/Redo; `saved_at` только после успешного сохранения SKP; open/view не меняют revision; внешнее JSON-изменение не меняет SKP revision/`updated_at`; observers никогда сами не создают ревизии; observers обнаруживают и передают изменения в контролируемый механизм | `data_model.md` §2/INV-27, `storage_spec.md` §4, `api_contracts.md` §1/§6, `geometry_spec.md` §4/§6, `AGENTS.md` |

## D. Findings: Closed / Remaining

Шкала серьёзности: Critical, High, Medium, Low. «Closed» означает, что противоречие/пробел устранены в консолидированной документации; это не означает проверку поведения SketchUp API.

### D.1 Закрытые находки Phase 0.5

#### Architecture findings (ARCH-01…ARCH-20)

| ID | Severity | Статус | Как закрыто / ссылки |
|---|---|---|---|
| ARCH-01 | Critical | Closed | Статусы ADR точно зафиксированы; Proposed не повышены: `adr/*`, §B |
| ARCH-02 | High | Closed | Убраны `if approved`; ADR-015/016 обязательны: `roadmap.md` Phase 2/3 |
| ARCH-03 | High | Closed | Матрица модуль→сервис→операции: `architecture.md` §4, `api_contracts.md` §4–5 |
| ARCH-04 | Critical | Closed | Полный lifecycle CableRun/ConduitRun/CableCore/sections: `data_model.md` §6, `api_contracts.md` CableService |
| ARCH-05 | High | Closed | Q-07/Q-08/Q-18; удалены `assign_device`/дубли: `api_contracts.md` §4, `data_model.md` §5/§8 |
| ARCH-06 | High | Closed | Q-15: внешние файловые операции только вне Operation: `api_contracts.md` §6, `storage_spec.md` §5 |
| ARCH-07 | High | Closed (контракт) | Q-17: idempotency key/scope/TTL/replay/queue: `bridge_spec.md` §5.1, `api_contracts.md` §7; механизм хранения требует P-03/P-08 (OPEN-04) |
| ARCH-08 | High | Closed | Единый envelope request/response/error/event, `api_version`, `request_id`: `api_contracts.md` §2, `bridge_spec.md` §2 |
| ARCH-09 | Medium | Closed (контракт) | Последовательная очередь мутаций, read-конкурентность, progress/timeout: `bridge_spec.md` §5, `api_contracts.md` §7; реальная конкурентность — RISK-15/P-08 |
| ARCH-10 | Medium | Closed | Единый structured error `{code,message,details}` + каталог кодов: `api_contracts.md` §2.2/§3, `bridge_spec.md` §6 |
| ARCH-11 | Medium | Closed | Component diagram отражает все модули/слои/Geometry/DRC/Export/Localization: `uml/component_diagram.md` |
| ARCH-12 | Medium | Closed | Sequence дополнена validation/error/abort/idempotency/events/Geometry/Storage: `uml/bridge_sequence.md` |
| ARCH-13 | High | Closed | Sync state machine и правила SKP↔JSON/Save As/restart: `storage_spec.md` §6, `architecture.md` §7; API-поведение — RISK-11/17/P-04/P-05 |
| ARCH-14 | Medium | Partially closed / OPEN-06 | Chunking конфигурируемый, монолит запрещён; численные пороги отложены до P-02/P-05/P-10/P-11: `storage_spec.md` §2.1/§8, `testing.md` §5 |
| ARCH-15 | High | Closed | 5 уровней тестов, harness, fixtures, Windows/macOS, CI, gates: `testing.md` §1–6; численные бюджеты — OPEN-06 |
| ARCH-16 | Medium | Closed | `ru`/`uk`/`en`, UI vs project language, pluralization, formatting, placeholders: `localization.md`, `adr/ADR-010` |
| ARCH-17 | Medium | Closed | StandardsProfile, активный профиль, DRC findings/recalc: `data_model.md` §5, `api_contracts.md` Standards/DRC/Project |
| ARCH-18 | Low | Partially closed / OPEN-07 | Dependency rules описаны, проверка в CI/линтере заявлена; конкретная структура каталогов и lint-правила будут определены в Phase 1 scaffolding: `architecture.md` §5, `testing.md` §4 |
| ARCH-19 | High | Closed | Catalog lifecycle, отделение Sketchup::ComponentDefinition, версия/импорт/экспорт: `data_model.md` §4, `api_contracts.md` CatalogService, Q-03/Q-20 |
| ARCH-20 | Medium | Closed | Единая модель revision/schema/timestamps/tombstones: `data_model.md` §2, `storage_spec.md` §4, `api_contracts.md` §1/§7; Undo detection — RISK-04/P-03/P-07 |

#### Data model findings (DM-01…DM-20)

| ID | Severity | Статус | Как закрыто / ссылки |
|---|---|---|---|
| DM-01 | Critical | Closed | Q-03: Device — специализация ComponentInstance без UUID: `data_model.md` §4, INV-07/08, ER |
| DM-02 | Critical | Closed | Атрибуты всех ключевых сущностей: `data_model.md` §3–6 |
| DM-03 | Critical | Closed (рабочее имя) | ConduitRun↔Route/Segment через `RouteSpan`; CableInstallationSection как связующий участок: `data_model.md` §6, ER; имя — OPEN-02 |
| DM-04 | Critical | Closed | Q-07: Circuit membership через Terminal + ElectricalConnection; `assign_device` удалён: `data_model.md` §5, `api_contracts.md` §4 |
| DM-05 | High | Closed | Terminal templates/fields; Electrical/Control connections fields; multiway via Definition/Terminal/links: `data_model.md` §4–5, ADR-016 |
| DM-06 | High | Closed | Q-08: удалены `panel_uuid`/`protection_ref`/`cable_spec_id` из Circuit; явные links: `data_model.md` §5, INV-15/16/17 |
| DM-07 | High | Closed | Q-04: ZoneSpace N:M, один Floor, Space 0..1, нет `floor_uuid`: `data_model.md` §3, ADR-018 |
| DM-08 | High | Closed | Общий конверт записи, `project_uuid`/`entity_uuid`, timestamps, tombstones: `data_model.md` §2, `storage_spec.md` §2/§4 |
| DM-09 | High | Closed | UUID v4, явные `_uuid` ссылки, `project_uuid`; строковые catalog keys/version отделены: `data_model.md` §2/§4 |
| DM-10 | High | Closed | Перечисления и value objects v1.0: `data_model.md` §10 |
| DM-11 | High | Closed | Q-11/Q-25: revision/schema_version/timestamps separated: `data_model.md` §2, `storage_spec.md` §4 |
| DM-12 | High | Closed | Каталог инвариантов INV-01…INV-32: `data_model.md` §9 |
| DM-13 | Medium | Closed | Единый `geometry_refs` индекс + `GeometryReference` для любых сущностей: `data_model.md` §2/§11, `geometry_spec.md` §2 |
| DM-14 | Medium | Closed | StandardsProfile определён; cable/conduit spec — типизированные поля/снимки, не отдельные сущности; derived результаты не источник истины: `data_model.md` §5–6 |
| DM-15 | Medium | Closed | Derived fields (lengths/area/load) — вычисляемые/кэшируемые: `data_model.md` §1/§3/§5–6, INV-21 |
| DM-16 | Medium | Closed | Правило `properties` JSON-compatible + schema validation: `data_model.md` §2, INV-32 |
| DM-17 | Medium | Closed | Кардинальности Q-05/Q-06, CableRun 0..1 Circuit, sections/conduit: `data_model.md` §6–7, ER |
| DM-18 | Medium | Closed | Tombstone lifecycle, no resurrection, controlled purge, INV-31: `data_model.md` §2/§9, `storage_spec.md` §4 |
| DM-19 | Low | Closed | Пример записи использует валидные UUID и полный конверт: `data_model.md` §12 |
| DM-20 | Medium | Closed | Route↔CableRun N:M через sections, reuse Route, Circuit 0..1 на CableRun: `data_model.md` §6–7, Q-06/Q-18 |

### D.2 Оставшиеся находки / открытые вопросы

| ID | Severity | Статус | Описание | Ссылки / следующее действие |
|---|---|---|---|---|
| OPEN-01 | Medium | Open (не решается самостоятельно) | Q-06: детали назначения жил `CableCore` (как core связывается с цепями/соединениями/кабелем) явно оставлены TBD; в модели используются nullable поля как архитектурная заготовка, но окончательная семантика не утверждена | `data_model.md` §6, INV-18, `api_contracts.md` CableService; требуется решение архитектора/домена до реализации multi-circuit cores |
| OPEN-02 | Low | Open (naming) | `CableInstallationSection` — рабочее название связующей сущности; Q-05 не утверждает его как ADR-термин | `data_model.md` §6, `adr/ADR-015`; подтвердить имя до schema freeze/Phase 2 |
| OPEN-03 | High (Phase 1 blocker) | Open / Unverified | Все RISK-01…RISK-20 не проверены; P-01…P-12 не выполнены; SketchUp Pro 2024+ отсутствует в среде; нельзя утверждать работоспособность API | §E, `docs/validation/sketchup_api_risks.md`, `prototype_plan.md`, `testing.md` §6 |
| OPEN-04 | High (technical) | Open / Unverified | Механизм обнаружения Undo/Redo и сохранения монотонности revision; независимость журнала идемпотентности от доменного Undo; поведение вложенных operations/abort | `storage_spec.md` §5, `api_contracts.md` §6–7, `bridge_spec.md` §5.1; P-03/P-07/P-08, RISK-03/04/15 |
| OPEN-05 | High (technical) | Open / Unverified | Atomic write/rename на Windows/macOS, Save As/unsaved model, `saved_at` через observers, поведение `persistent_id`/`instance_path`, sync state после аварии | `storage_spec.md` §6–8, `geometry_spec.md` §2/§4; P-04/P-05/P-07, RISK-05/06/11/12/17 |
| OPEN-06 | Medium | Open / Deferred | Численные performance/release бюджеты и thresholds chunking не установлены; зависят от P-02/P-05/P-10/P-11 и утверждения архитектора | `storage_spec.md` §2.1/§8, `testing.md` §5, ARCH-14; P-02/P-05/P-10/P-11 |
| OPEN-07 | Low | Open / Deferred | Конкретная структура каталогов кода и lint/тесты dependency rules не зафиксированы (только правила и обязанность проверки в CI) | `architecture.md` §5, `testing.md` §4, ARCH-18; Phase 1 scaffolding |

### D.3 Примечание о сохранении истории Phase 0.5

Файлы `docs/validation/architecture_audit.md`, `data_model_audit.md`, `sketchup_api_risks.md`, `prototype_plan.md`, `validation_report.md` сохранены без удаления как исторические материалы Phase 0.5. В них остаются старые вопросы/формулировки, включая ссылку `P-13` для RISK-20 в таблице рисков Phase 0.5. Актуальная нормативная трактовка:
- P-13 не существует; RISK-20 привязан к P-01, P-08, P-12 (см. `testing.md` §6 и §E ниже).
- P-11 в Phase 0.5 формулировался как decision spike по XLSX; решением Q-23 XLSX обязателен, поэтому P-11 проверяет зависимость/подход/формат XLSX, а не отмену XLSX (`roadmap.md` Gate before Phase 1).
- Исторические отчёты не используются как доказательство закрытия рисков или проверки API.

## E. SketchUp API Risks Status & Prototypes

Окружение для всех проверок: реальный **SketchUp Pro 2024 (минимум) и актуальная поддерживаемая версия**, **Windows и macOS**; фиксировать точные версии SketchUp/Ruby/CEF/ОС. Статус всех рисков: **Unverified** (ни один прототип не выполнялся).

| Risk | Описание | Влияние | Прототип(ы) | Критерии прохождения | Окружение | Статус |
|---|---|---|---|---|---|---|
| RISK-01 | Лимиты размера/типа/количества AttributeDictionary и производительность при десятках тысяч записей; риск большого JSON в атрибуте | Замедление/отказ хранения, размер SKP | P-02, P-10 | 10k JSON-записей (~10MB): запись ≤10с, чтение ≤5с, save/open ≤10с (уточняется замером); 100% читается после reopen; при превышении лимит документирован и есть fallback chunking; модель не повреждена | SKP 2024+ Win/macOS | Unverified |
| RISK-02 | Поведение AttributeDictionary с Unicode, вложенными структурами, nil, длинными ключами/значениями, точностью Float | Потеря/искажение данных после reopen | P-02 | 100% тестовых значений (Unicode RU/UK, Float, Array/Hash/nil, длинные строки) round-trip после save/reopen без потерь; лимиты и ошибки задокументированы; модель остаётся открываемой | SKP 2024+ Win/macOS | Unverified |
| RISK-03 | Вложенные `start_operation`, исключения внутри Operation, корректность `abort_operation` для атрибутов и геометрии | Неконсистентное состояние/невозможность Undo | P-03 | После abort/исключения нет ни геометрии, ни атрибутов отменённой команды; вложенный `start_operation` исследован, выбран безопасный паттерн; 100 циклов create/undo/redo без утечек/ошибок | SKP 2024+ Win/macOS | Unverified |
| RISK-04 | Undo/Redo восстанавливает ли атрибуты/persistent_id/ссылки согласованно с геометрией; влияние `disable_ui`/transparent; детектирование Undo/Redo | Рассинхронизация домена и геометрии, неверная revision | P-03, P-07 | После Undo/Redo данные, геометрия и ссылки согласованы; Redo идентичен состоянию до Undo; механизм обнаружения Undo/Redo проверен и сохраняет монотонную revision | SKP 2024+ Win/macOS | Unverified |
| RISK-05 | Сохранение/поиск `persistent_id` после save/reopen, Save As, copy/paste, clone, Undo/Redo; `entityID` между сессиями | Потеря геометрических ссылок | P-04 | После save/reopen 100% из 1000 ссылок восстановлены по persistent_id за ≤2с (или зафиксировано время/индексация); поведение Save As/copy/Undo задокументировано; вложенные `instance_path` разрешаются | SKP 2024+ Win/macOS | Unverified |
| RISK-06 | Copy/paste `ElectroPro_Root`/компонентов создаёт дубли UUID; `model.guid` при Save As; обнаружение клонов | Дубликаты/ложная привязка проекта | P-04 | 100% созданных тестом дублей UUID обнаружены; `model.guid`/аналог проверен до/после Save As; стратегия обработки дублей (без молчаливого удаления) проверена | SKP 2024+ Win/macOS | Unverified |
| RISK-07 | Конвертация мм↔дюймы/`Length`/Float, округление и tolerance | Накопление ошибок длин/позиций | P-06 | Ошибка позиции после прямого/обратного преобразования ≤0,01 мм на 1000 объектах; tolerance и правила округления зафиксированы | SKP 2024+ Win/macOS | Unverified |
| RISK-08 | Размещение на стене/полу/потолке: raycast/нормаль/локальные оси, трансформации, зеркальные/масштабированные/вложенные instance | Неверная ориентация/позиция устройств | P-06, P-09 | Raycast находит поверхность (включая вложенные группы) с ожидаемой нормалью; 1000 размещений с корректной ориентацией и `mounting_height_mm`; время/размер файла зафиксированы; особые случаи обработаны или явно ограничены | SKP 2024+ Win/macOS | Unverified |
| RISK-09 | Построение/перестроение маршрутной и 3D-геометрии, производительность и размер файла; удаление только своих entity | Тормоза/повреждение чужой геометрии | P-07, P-10 | Rebuild 1000 сегментов ≤5с (или согласованный бюджет); инкрементальное изменение 10 сегментов затрагивает только их геометрию; удаление не затрагивает чужие объекты; entity count/размер SKP зафиксированы | SKP 2024+ Win/macOS | Unverified |
| RISK-10 | Обнаружение ручных правок через observers без рекурсии/утечек; native move/scale/erase/Undo; reconciliation | Потеря/дублирование данных или зацикливание | P-07 | 100% тестовых ручных перемещений/удалений обнаружены; плагин не перезаписывает геометрию автоматически; 0 лишних рекурсивных событий; observer lifecycle и Undo проверены | SKP 2024+ Win/macOS | Unverified |
| RISK-11 | Файловый I/O `.electropro/`: права, кириллица/пробелы/UNC/сетевые диски, macOS sandbox, `model.path` пуст, Save As, atomic rename | Невозможность/частичная запись snapshot | P-05 | Temp+rename работает в целевом каталоге на Windows/macOS, включая путь с кириллицей; существующий destination обрабатывается безопасно; случай `model.path.nil?`/Save As имеет явную политику; частичный файл не остаётся | SKP 2024+ Win/macOS | Unverified |
| RISK-12 | Внешний JSON не откатывается SketchUp Undo/abort; сбой записи/нехватка места; запись внутри Operation | Рассинхронизация/потеря snapshot | P-05 | Внешняя запись не выполняется внутри Operation; при сбое старый валидный snapshot нетронут; temporary/partial файлы удаляются; sync state корректен; Undo не откатывает JSON автоматически | SKP 2024+ Win/macOS | Unverified |
| RISK-13 | Производительность/память JSON parse/generate, canonical hash, Float/Unicode/порядок ключей, доступность stdlib `json`/`digest` | Некорректный hash/конфликты/медленный экспорт | P-05, P-10 | Одинаковые логические данные дают одинаковый SHA-256 независимо от порядка ключей/нестабильных timestamp; изменение значимого поля меняет hash; round-trip hash идентичен; 10k записей generate+parse ≤5с (уточняется замером); stdlib доступны | SKP 2024+ Win/macOS | Unverified |
| RISK-14 | HtmlDialog payload/limits (`skp:`/`execute_script`), JSON/UTF-8, порядок callback, закрытие/повторное открытие диалога | Обрезка данных/зависание UI | P-08 | Payload минимум 100KB (цель 1MB) проходит без обрезки/искажений в обе стороны; RU/UK/EN и спецсимволы round-trip; 100 последовательных запросов с совпадающим `request_id`; 10 in-flight без зависаний; закрытие диалога во время запроса и повторное открытие безопасны | SKP 2024+ Win/macOS | Unverified |
| RISK-15 | Главный поток Ruby, несколько in-flight, долгие операции/progress, JS timeout, невозможность прерывания Ruby callback | Гонки/зависание/потеря результата | P-08 | Долгая операция обновляет progress не дольше согласованного интервала (например, 200мс) либо фиксируется невозможность/fallback; JS timeout срабатывает и не запускает повторную Ruby-операцию; поведение главного потока и очереди документировано | SKP 2024+ Win/macOS | Unverified |
| RISK-16 | Загрузка/создание `Sketchup::ComponentDefinition` из каталога, shared definitions, `make_unique`, purge, рост SKP, вложенность | Потеря связи Definition↔Instance/раздувание файла | P-09 | 1000 экземпляров из 5 определений имеют уникальные UUID; после save/reopen/copy/paste/Save As связи и UUID сохраняются/корректно обрабатываются; обновление каталога не меняет snapshot без явной команды; purge не ломает связи; вложенные transforms корректны | SKP 2024+ Win/macOS | Unverified |
| RISK-17 | Отслеживание сохранения SKP (Ctrl+S/Save As), `saved_at`/snapshot, надёжность observers; плагин может быть не загружен при открытии | Неверный `saved_at`, пропущенный save/статус sync | P-04, P-05 | Проверено, как фиксируется успешное сохранение SKP (observer или явная команда); `saved_at` обновляется только после успешного сохранения; Save As/reopen не дают ложной привязки; сценарий без загруженного плагина описан | SKP 2024+ Win/macOS | Unverified |
| RISK-18 | Версии Ruby/stdlib/gems в SketchUp, различия Windows/macOS, отсутствие XLSX в stdlib, упаковка `.rbz`, запрет записи в каталог расширения | Невозможность запуска/экспорта | P-01, P-11 | Расширение загружается на обеих ОС/версиях; зафиксированы точные версии SketchUp/Ruby/CEF; необходимые stdlib доступны; выбранный подход XLSX (обязателен по Q-23) и CSV проверен на обеих ОС; упаковка `.rbz` воспроизводима | SKP 2024+ Win/macOS | Unverified |
| RISK-19 | Большие проекты: обход `model.entities`, поиск по persistent_id, load/save, rebuild, инвалидация; отсутствие численных бюджетов | Неприемлемая производительность | P-10 | Для датасетов 100/1000/5000 устройств и 300/3000/15000 сегментов получены воспроизводимые метрики на Windows и macOS; нет падений/повреждений; метрики стабильны (±20% между повторами); бюджеты предложены и утверждены; узкие места/fallback задокументированы | SKP 2024+ Win/macOS | Unverified |
| RISK-20 | Кириллица RU/UK в HtmlDialog/отчётах, шрифты, locale-коды, форматирование без ICU, локализованные имена Undo | Некорректное отображение/форматирование | P-01, P-08, P-12 | 100% тестовых ключей ru/uk/en разрешаются, missing key логируется; placeholders проверяются; RU/UK отображаются корректно в HtmlDialog и аннотациях; число/дата/единицы форматируются по locale без внешней зависимости или с документированным решением; плюрализация ru/uk/en проверена | SKP 2024+ Win/macOS | Unverified |

### E.1 Статус прототипов P-01…P-12

| Прототип | Область | Статус |
|---|---|---|
| P-01 | Environment & Packaging Inventory | Not executed / Unverified |
| P-02 | AttributeDictionary Capacity, Types & Performance | Not executed / Unverified |
| P-03 | Transaction, Abort & Undo/Redo Semantics | Not executed / Unverified |
| P-04 | Identity, persistent_id & Copy/Save As | Not executed / Unverified |
| P-05 | JSON Snapshot, Canonical Hash, Conflict & Atomic Write | Not executed / Unverified |
| P-06 | Units, Placement & Wall Surface Geometry | Not executed / Unverified |
| P-07 | Geometry Projection, Rebuild & User-Edit Detection | Not executed / Unverified |
| P-08 | HtmlDialog Bridge Payload, Lifecycle & Concurrency | Not executed / Unverified |
| P-09 | Component Definition/Instance & Catalog Loading | Not executed / Unverified |
| P-10 | Performance Baseline / Synthetic Project | Not executed / Unverified |
| P-11 | XLSX/CSV Export Dependency & Format Validation | Not executed / Unverified; XLSX обязателен по Q-23 |
| P-12 | Localization & Formatting Spike | Not executed / Unverified |

Порядок из `prototype_plan.md` сохранён: P-01 → P-02/P-03 → P-04/P-05 → P-06/P-07 → P-08 → P-09 → P-12 → P-10; P-11 может выполняться параллельно после P-01. Результаты должны фиксироваться в `docs/validation/prototype_results/`; только по фактическим результатам статусы RISK могут меняться с Unverified.

## F. Git Changes

### F.1 Состояние репозитория

- Ветка: `init_commit`; базовый коммит: `790a9c6 Initial commit`.
- Все проектные файлы находятся в **untracked** состоянии (`??`); отслеживаемого baseline в Git нет, поэтому `git diff --stat` пуст.
- Коммиты и staging не выполнялись (задача не требовала commit).
- `ElectroPro.zip` не изменялся: SHA-256 `2cc38a792dfedd67b13c3336e44ba46d67f2ce4c564c208c50632d298572a6f9`.
- `docs/validation.zip` и исторические отчёты Phase 0.5 не удалялись.
- Удалений файлов проекта нет.

### F.2 Изменённые/созданные файлы

- `README.md` — статус Phase 0.7, решения, состав пакета, gate P-01…P-12.
- `AGENTS.md` — практические правила для будущих исполнителей: Q-01…Q-25, ownership, storage/API/geometry/testing, запрет самостоятельного повышения ADR.
- `architecture.md` — слои, модули-владельцы (Q-18), обязательные решения, транзакции/sync/geometry.
- `data_model.md` — полная консолидированная доменная модель, envelope, `project_uuid`/`entity_uuid`, timestamps/tombstones, Q-03…Q-09/Q-18/Q-19/Q-24, INV-01…INV-32.
- `storage_spec.md` — manifest/chunks, JSON snapshot, canonical hash, schema/migrations, tombstones, timestamps, Undo/transactions, sync state machine, atomic write/recovery.
- `api_contracts.md` — версионирование, unified envelopes, каталог ошибок, сервисы/модули, операции, транзакции, идемпотентность/очередь, DRC/экспорт.
- `bridge_spec.md` — request/response/event envelopes (`name`/`payload`), `api_version`, lifecycle, idempotency/queue/concurrency/timeout, validation/security.
- `geometry_spec.md` — `ElectroPro_Root` (marker/root_version), структура, `GeometryReference`/`instance_path`, reconciliation, rebuild, Undo.
- `localization.md` — `ru`/`uk`/`en`, UI/project language, fallback, pluralization, formatting/validation.
- `testing.md` — 5 уровней тестирования, harness, fixtures, Windows/macOS, CI, release gates, карта RISK-01…20 → P-01…12.
- `roadmap.md` — Q RESOLVED, ADR-015…018 mandatory, удалены `if approved`, отдельный Gate P-01…P-12 до Phase 1.
- `adr/ADR-001…ADR-018` — точные статусы и консолидационные примечания (содержимое истории сохранено).
- `uml/entity_relationships.md`, `uml/component_diagram.md`, `uml/bridge_sequence.md` — актуализированы под Q-01…Q-25.
- `docs/validation/phase_0_7_validation_report.md` — данный отчёт.
- `docs/validation/architecture_audit.md`, `data_model_audit.md`, `sketchup_api_risks.md`, `prototype_plan.md`, `validation_report.md` — сохранены без удаления и без переписывания истории.

### F.3 Фактический вывод Git

`git status --short` (после создания отчёта):

```text
?? AGENTS.md
?? ElectroPro.zip
?? README.md
?? adr/
?? api_contracts.md
?? architecture.md
?? bridge_spec.md
?? data_model.md
?? docs/
?? geometry_spec.md
?? localization.md
?? roadmap.md
?? storage_spec.md
?? testing.md
?? uml/
```

`git diff --stat`:

```text
(пусто — все файлы untracked в базовом репозитории; см. F.1)
```

## G. Recommendation / Phase 1 Readiness

1. **Документационная готовность:** консолидированный baseline Phase 0.7 готов к использованию как единый источник архитектурных контрактов; Q-01–Q-25 отражены, статусы ADR точны, UML согласован с `data_model.md`.
2. **Phase 1 начинать нельзя** до прохождения Gate before Phase 1: необходимо выполнить P-01…P-12 в реальной среде SketchUp Pro 2024+ (Windows и macOS), зафиксировать точные версии окружения, результаты и Pass/Fail по критериям из §E и `prototype_plan.md`.
3. **Блокеры Phase 1:**
   - RISK-01…RISK-20 — все Unverified (включая критические RISK-03/04/05/14); нет фактических подтверждений поведения API.
   - OPEN-04/OPEN-05 — механизмы Undo/Redo, revision, idempotency journal, atomic write, Save As/saved_at, persistent_id/instance_path требуют практической проверки.
   - OPEN-06 — численные performance/release бюджеты и chunking thresholds не утверждены до P-02/P-05/P-10/P-11.
4. **Практические проверки перед реализацией:**
   - P-01 первым (окружение/stdlib/расширение/HtmlDialog);
   - P-02/P-03 → P-04/P-05 → P-06/P-07 → P-08 → P-09 → P-12 → P-10;
   - P-11 параллельно: подтвердить подход к обязательному XLSX (Q-23) и CSV на обеих ОС;
   - проверить Windows/macOS, пути с кириллицей, Save As, copy/paste, Undo/Redo, закрытие/повторное открытие HtmlDialog, большие payload;
   - по фактическим результатам обновить статусы рисков, выбрать/утвердить fallback и численные бюджеты.
5. **Открытые вопросы архитектору/домену (не решались самостоятельно):**
   - OPEN-01: окончательная семантика назначения `CableCore` разным цепям/соединениям (Q-06 TBD) — до реализации multi-circuit cores.
   - OPEN-02: подтвердить или заменить рабочее имя `CableInstallationSection` (Q-05) до schema freeze/Phase 2.
6. **Условие старта Phase 1:** все критические/High риски подтверждены или имеют одобренный fallback; результаты прототипов сохранены в `docs/validation/prototype_results/`; OPEN-01/OPEN-02 закрыты или явно отложены архитектором; численные бюджеты утверждены. Только после этого можно создавать repository skeleton, loader и первые пользовательские workflows.

**Итоговый статус: `PHASE 0.7 — COMPLETED WITH BLOCKERS`**  
Документационная консолидация и статический re-audit завершены; блокеры относятся к технической валидации SketchUp API и открытым техническим вопросам перед Phase 1.
