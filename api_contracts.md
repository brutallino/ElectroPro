# Application API Contracts

Версия: Phase 0.7 consolidated (Q-07, Q-08, Q-10, Q-11, Q-15, Q-16, Q-17, Q-18, Q-19, Q-23, Q-25). Транспортные сообщения Ruby↔JavaScript описаны в `bridge_spec.md` и используют тот же формат.

## 1. Версионирование

- `api_version` — версия контракта Application/Bridge API (строка, например `"1.0"`). Независима от `schema_version` данных и от `storage_format_version`.
- `schema_version` — версия логической схемы доменных записей (`data_model.md`).
- `project_uuid`/`entity_uuid` — проектные/доменные идентификаторы; `request_id`/`api_version` — поля API-конверта. Они не смешиваются и не подменяют друг друга.
- Несовместимое изменение API увеличивает `api_version`; несовместимое изменение данных — `schema_version`.

## 2. Единый envelope

Все запросы JS→Ruby и ответы/события Ruby→JS используют JSON-compatible DTO. Обязательные поля проекта/сущностей перечислены в `data_model.md`.

### 2.1 Request

```json
{
  "api_version": "1.0",
  "request_id": "f1e2d3c4-b5a6-4788-9900-112233445566",
  "method": "components.create_instance",
  "payload": {
    "project_uuid": "5f4e3d2c-1b0a-4f9e-8d7c-6b5a49382716",
    "definition_uuid": "2a1b3c4d-5e6f-4071-8293-a4b5c6d7e8f9",
    "space_uuid": null,
    "position_mm": {"x": 1000, "y": 2000, "z": 300}
  }
}
```

Правила:
- `request_id` — UUID, сгенерированный Ruby для исходящих вызовов или клиентом для входящих; уникален для каждого mutating request.
- `method` — allowlist `module.operation`; API версии поддерживают только объявленные методы.
- `payload` — JSON object, валидируется по JSON Schema/эквивалентной схеме конкретного метода. Для project-scoped методов payload содержит `project_uuid` (либо запрос привязан к открытому проекту); несовпадение/отсутствие обязательного `project_uuid` → ошибка валидации без мутации.

### 2.2 Response

Успех:

```json
{
  "api_version": "1.0",
  "request_id": "f1e2d3c4-b5a6-4788-9900-112233445566",
  "success": true,
  "data": {"entity_uuid": "7c8f2b1e-3a4d-4e5f-9a10-112233445566"},
  "error": null,
  "meta": {"revision": 15}
}
```

Ошибка:

```json
{
  "api_version": "1.0",
  "request_id": "f1e2d3c4-b5a6-4788-9900-112233445566",
  "success": false,
  "data": null,
  "error": {
    "code": "DOMAIN_INVARIANT_VIOLATION",
    "message": "ComponentInstance cannot reference a missing Space.",
    "details": {
      "message_key": "errors.domain.invariant_violation",
      "parameters": {"field": "space_uuid"},
      "entity_uuid": "7c8f2b1e-3a4d-4e5f-9a10-112233445566",
      "severity": "error"
    }
  },
  "meta": {"revision": 15}
}
```

Правила:
- `success=true` → `data` содержит результат, `error=null`.
- `success=false` → `data=null`, `error` содержит ровно `{code, message, details}`.
- `code` — стабильный машинный идентификатор из единого каталога ошибок; не переводится.
- `message` — локализованное человекочитаемое сообщение по текущему UI/project locale (fallback EN); не используется как идентификатор.
- `details` — структурированный объект (JSON-compatible): параметры, `message_key`, `entity_uuid`, `severity`, `field`, `violations` и т.п. по каталогу.
- `meta.revision` — проектная ревизия после выполнения (или текущая для query/error).
- `api_version` присутствует в каждом сообщении.

### 2.3 Event

Событие — уведомление о состоянии, не ответ на request и не способ изменения данных:

```json
{
  "api_version": "1.0",
  "name": "project.revision_changed",
  "payload": {
    "project_uuid": "uuid",
    "revision": 16,
    "updated_at": "2026-12-26T10:10:00Z"
  }
}
```

- Событие имеет поля `name` и `payload` (плюс `api_version`); `name` — allowlist, не переводится; payload версионируется через `api_version`.
- События не изменяют доменные данные; UI не мутирует модель напрямую.
- Примеры: `project.revision_changed`, `component_instance.created`, `component_instance.updated`, `route.updated`, `cable_run.updated`, `calculation.invalidated`, `drc.completed`, `operation.progress`, `operation.completed`, `operation.failed`, `sync.state_changed`.

## 3. Каталог ошибок

Единый каталог кодов поддерживается в одном месте (код + `message_key` + описание + данные `details`). Примеры обязательных групп (полный перечень ведётся в коде/локализациях и проверяется тестом):

- Bridge/API: `API_INVALID_ENVELOPE`, `API_UNSUPPORTED_VERSION`, `API_UNKNOWN_METHOD`, `API_VALIDATION_ERROR`, `API_PAYLOAD_TOO_LARGE`, `API_REQUEST_IN_PROGRESS`, `API_INTERNAL_ERROR`.
- Domain/Application: `DOMAIN_ENTITY_NOT_FOUND`, `DOMAIN_INVARIANT_VIOLATION`, `DOMAIN_DUPLICATE_ENTITY`, `DOMAIN_OPERATION_NOT_ALLOWED`.
- Spatial: `SPATIAL_INVALID_PARENT`, `SPATIAL_ZONE_SPACE_FLOOR_MISMATCH`.
- Component/Catalog: `CATALOG_DEFINITION_NOT_FOUND`, `COMPONENT_INVALID_PLACEMENT`, `COMPONENT_SNAPSHOT_UPDATE_REQUIRED`.
- Electrical: `ELECTRICAL_PANEL_CIRCUIT_MISMATCH`, `ELECTRICAL_MAIN_PROTECTION_CONFLICT`, `ELECTRICAL_PROTECTION_DEVICE_CONFLICT`.
- Connection: `CONNECTION_TERMINAL_NOT_FOUND`, `CONNECTION_SELF_LINK_FORBIDDEN`, `CONNECTION_DUPLICATE`, `CONNECTION_TYPE_MISMATCH`.
- Routing/Cable: `ROUTING_GRAPH_INVALID`, `ROUTING_SEGMENT_NODE_MISMATCH`, `CABLE_SECTION_INVALID`, `CABLE_CONDUIT_OVERLAP_INVALID`.
- Storage/Sync: `STORAGE_SCHEMA_UNSUPPORTED`, `STORAGE_HASH_MISMATCH`, `STORAGE_SNAPSHOT_CORRUPT`, `SYNC_REVISION_CONFLICT`, `SYNC_PROJECT_UUID_MISMATCH`, `SYNC_WRITE_FAILED`, `SYNC_READ_FAILED`, `STORAGE_IDEMPOTENCY_CONFLICT`.

## 4. Модули, владельцы и Application Services (Q-18)

Каждая доменная сущность принадлежит ровно одному модулю. Модуль-владелец отвечает за создание, изменение, удаление и инварианты сущности. Другие модули не изменяют чужие сущности напрямую, а вызывают Application Services владельца.

| Модуль | Сущности-владельцы | Application Service |
|---|---|---|
| Project | Project | `ProjectService` |
| Spatial | Building, Floor, Zone, Space, ZoneSpace | `SpatialService` |
| Catalog | ComponentDefinition, CatalogItem | `CatalogService` |
| Component | ComponentInstance (включая Device specialization), Terminal | `ComponentService` |
| Electrical | Circuit, ElectricalPanel, ProtectionDevice (электрическая специализация), PanelCircuitLink, CircuitProtectionLink | `ElectricalService` |
| Routing | Route, Segment, Node | `RoutingService` |
| Cable | CableRun, CableCore, ConduitRun, CableInstallationSection | `CableService` |
| Connection | ElectricalConnection, ControlConnection | `ConnectionService` |
| Standards | StandardsProfile | `StandardsService` |
| Validation | DRC findings (вычисляемые) | `DRCService` |
| Calculations | вычисляемые результаты (нет доменных сущностей) | `CalculationService` |
| Documentation | отчёты (нет доменных сущностей) | `DocumentationService` |
| Export | CSV/XLSX exporters (нет доменных сущностей) | `ExportService` |
| Storage/Sync | snapshot/sync metadata (не доменные сущности) | `StorageService` |
| Localization | ресурсы локализации (не доменные сущности) | `LocalizationService` |
| Geometry (internal) | геометрическая проекция | `GeometryService` (только внутри command; не публичный mutation endpoint для JS) |

Правила ownership:
- `Device` не имеет собственной записи/сервиса-владельца: это функциональная специализация `ComponentInstance`; операции с устройствами идут через `ComponentService` (фильтрация по `functional_role`).
- `ProtectionDevice` разделяет `entity_uuid` с `ComponentInstance`: базовый экземпляр/терминал/геометрия принадлежат Component (`ComponentService`); электрические атрибуты/инварианты принадлежат Electrical (`ElectricalService`); создание/изменение использует координированную application-команду и публичные Application Services владельцев, не прямое изменение чужих записей.
- `CircuitService.assign_device` и `DeviceService` не входят в публичный контракт. Подключение устройств к цепи выполняется через `ComponentService` (терминалы) и `ConnectionService` (ElectricalConnection с `circuit_uuid`).
- `NodeService`, `PanelService`, `CircuitService` консолидированы в `RoutingService` и `ElectricalService` соответственно.

## 5. Операции сервисов

Все операции классифицируются как command (изменяет состояние) или query (только читает). Query не скрывает изменения модели.

### ProjectService
- Commands: `project.create`, `project.update_settings`, `project.set_project_locale`, `project.set_active_standards_profile`, `project.close`, `project.validate`.
- Queries: `project.get_metadata`, `project.get_summary`.

### SpatialService
- Commands: `spatial.create_building`, `spatial.update_building`, `spatial.delete_building`, `spatial.create_floor`, `spatial.update_floor`, `spatial.delete_floor`, `spatial.create_zone`, `spatial.update_zone`, `spatial.delete_zone`, `spatial.create_space`, `spatial.update_space`, `spatial.delete_space`, `spatial.link_zone_space`, `spatial.unlink_zone_space`.
- Queries: `spatial.get_tree`, `spatial.list_buildings`, `spatial.list_floors`, `spatial.list_zones`, `spatial.list_spaces`, `spatial.get_space`.
- Запрещены операции, выставляющие `floor_uuid` на ComponentInstance.

### CatalogService
- Commands: `catalog.import_catalog`, `catalog.export_catalog`, `catalog.upsert_definition`, `catalog.delete_definition`, `catalog.upsert_item`, `catalog.delete_item`, `catalog.validate_snapshot`.
- Queries: `catalog.search`, `catalog.get_definition`, `catalog.get_item`, `catalog.get_catalog_version`.

### ComponentService
- Commands: `components.create_instance`, `components.update_instance`, `components.move_instance`, `components.delete_instance`, `components.update_catalog_snapshot`, `components.ensure_terminals`, `components.create_terminal`, `components.update_terminal`, `components.delete_terminal`.
- Queries: `components.find_instances`, `components.list_instances`, `components.get_instance`, `components.list_terminals`, `components.list_devices` (проекция `ComponentInstance` по `functional_role`).
- `components.create_instance` принимает `definition_uuid`, опциональные `catalog_item_uuid`, `space_uuid`, позицию/ориентацию/монтаж; создаёт `ComponentInstance` с собственным `entity_uuid` и snapshot.

### ElectricalService
- Commands: `electrical.create_panel`, `electrical.update_panel`, `electrical.delete_panel`, `electrical.create_circuit`, `electrical.update_circuit`, `electrical.delete_circuit`, `electrical.link_circuit_to_panel`, `electrical.unlink_circuit_from_panel`, `electrical.create_protection_device`, `electrical.update_protection_device`, `electrical.delete_protection_device`, `electrical.set_main_protection`, `electrical.clear_main_protection`.
- Queries: `electrical.list_circuits`, `electrical.get_circuit`, `electrical.list_panels`, `electrical.get_panel`, `electrical.list_protection_devices`, `electrical.validate_electrical_topology`.
- `electrical.create_protection_device` координирует создание `ComponentInstance` через `ComponentService` и специализации `ProtectionDevice` модулем Electrical в одной транзакции; повторного UUID не создаётся.
- Нет `assign_device` и нет дублирующих `panel_uuid`/`protection_ref` в Circuit.

### RoutingService
- Commands: `routing.create_route`, `routing.update_route`, `routing.delete_route`, `routing.add_segment`, `routing.update_segment`, `routing.delete_segment`, `routing.split_segment`, `routing.create_node`, `routing.update_node`, `routing.delete_node`, `routing.merge_nodes`.
- Queries: `routing.get_route`, `routing.list_routes`, `routing.get_graph`, `routing.validate_graph`.

### CableService
- Commands: `cable.create_cable_run`, `cable.update_cable_run`, `cable.delete_cable_run`, `cable.assign_cable_run_to_circuit`, `cable.unassign_cable_run_from_circuit`, `cable.create_cable_core`, `cable.update_cable_core`, `cable.delete_cable_core`, `cable.assign_core_to_circuit`, `cable.create_conduit_run`, `cable.update_conduit_run`, `cable.delete_conduit_run`, `cable.set_conduit_route_spans`, `cable.create_installation_section`, `cable.update_installation_section`, `cable.delete_installation_section`, `cable.set_section_conduit`, `cable.clear_section_conduit`.
- Queries: `cable.list_cable_runs`, `cable.get_cable_run`, `cable.list_conduit_runs`, `cable.get_conduit_run`, `cable.list_installation_sections`, `cable.get_cable_path`.

### ConnectionService
- Commands: `connections.create_electrical_connection`, `connections.update_electrical_connection`, `connections.delete_electrical_connection`, `connections.connect_terminals`, `connections.disconnect_electrical`, `connections.create_control_connection`, `connections.update_control_connection`, `connections.delete_control_connection`, `connections.assign_connection_to_circuit`.
- Queries: `connections.list_connections`, `connections.get_terminal_connections`, `connections.validate_connections`.

### StandardsService
- Commands: `standards.import_profile`, `standards.validate_profile`.
- Queries: `standards.list_profiles`, `standards.get_profile`, `standards.get_active_profile`.
- Активация профиля для проекта выполняется `ProjectService.set_active_standards_profile` после валидации профиля через Standards.

### DRCService / CalculationService / DocumentationService / ExportService
- `drc.validate_project`, `drc.validate_entity`, `drc.list_findings`, `drc.recalculate` — query/расчёт; findings содержат `rule_code`, `severity`, `description`, `entity_refs`; DRC не изменяет проект.
- `calculations.calculate_cable_length`, `calculations.calculate_conduit_length`, `calculations.calculate_materials`, `calculations.calculate_load_summary` — вычисления; инвалидация зависимых результатов.
- `documentation.get_cable_journal`, `documentation.get_bill_of_materials`, `documentation.get_project_summary` — queries.
- `export.export_csv`, `export.export_xlsx` — генерация файлов; XLSX поддерживает несколько листов, форматирование, итоги и группировки: `panels`, `protection devices`, `cables`, `conduits/cable channels`, `sockets/switches`, `luminaires`, `material summary`. CSV — переносимый табличный экспорт.

### StorageService (sync/snapshot; не изменяет доменные сущности напрямую)
- Commands: `storage.export_snapshot`, `storage.import_snapshot`, `storage.restore_snapshot`, `storage.backup`, `storage.recover`, `storage.save_skp`, `storage.retry_sync`.
- Queries: `storage.get_sync_state`, `storage.inspect_revision`, `storage.inspect_snapshot`.
- `storage.import_snapshot`/`restore_snapshot` — только явные команды с проверкой schema/project_uuid/revision/content_hash и backup; автоимпорт запрещён. Восстановление применяет изменения через команды владельцев в контролируемой транзакции.
- `storage.save_skp` обновляет `saved_at` только после успешного сохранения SKP (поведение API проверяется прототипами RISK-17).

### GeometryService (internal)
- `geometry.rebuild_projection`, `geometry.create`, `geometry.update`, `geometry.remove` — вызываются только внутри command-транзакции владельца; не публикуются для прямого вызова из JS. Не открывают собственную SketchUp Operation.

### LocalizationService
- Queries: `localization.translate`, `localization.get_supported_locales`, `localization.format_number`, `localization.format_date`, `localization.format_unit`.
- UI locale — отдельная настройка UI; язык проекта (`Project.locale`) меняется через `project.set_project_locale`.

## 6. Command / query и транзакционная граница

1. Bridge принимает request, проверяет `api_version`, envelope и JSON Schema payload; проверяет allowlist.
2. Для mutating request проверяется idempotency journal по `(project_uuid, request_id)`; повтор завершённой команды возвращает сохранённый ответ без выполнения.
3. Mutating commands ставятся в единую последовательную очередь.
4. Command handler валидирует доменные инварианты и права владельцев.
5. Открывается **одна** SketchUp Operation (`model.start_operation`).
6. Выполняются изменения через владельческие Application Services, repositories и внутренний `GeometryService`. Внутренние сервисы не открывают вложенные SketchUp Operations.
7. Обновляются доменные записи, `revision`, `updated_at`, tombstones; внешние файловые операции не выполняются.
8. При успехе — `commit_operation`; при исключении/ошибке — `abort_operation`, ревизия/время не меняются, состояние модели откатывается.
9. После успешного commit результат и `request_id` фиксируются в журнале идемпотентности (служебные метаданные bridge/service, не доменная ревизия и не `content_hash`) и возвращается response envelope; механизм хранения журнала, не откатываемый доменным Undo, требует проверки в P-03/P-08 (см. `bridge_spec.md` §5.1).
10. Внешняя persistence (JSON export/backup) выполняется **отдельно после завершения SketchUp Operation** (Q-15). Ошибка внешней записи не откатывает SKP, переводит sync state в `SKP_DIRTY` или `SYNC_ERROR` и не требует повторного выполнения пользовательской команды; повтор синхронизации использует `StorageService.retry_sync`/`export_snapshot` с прежним/новым request_id согласно §7.

Внешние файловые операции внутри SketchUp Operation запрещены. Undo/Redo восстанавливает доменные данные и геометрию согласованно; Undo/Redo создаёт новую ревизию (механизм детектирования — RISK-04/P-03/P-07, см. `storage_spec.md`).

## 7. Идемпотентность, очередь, конкурентность, долгие операции (Q-17)

- Каждый mutating request имеет уникальный `request_id`.
- Повтор с тем же `request_id` не выполняется повторно: если запись завершена — возвращается сохранённый response; если выполняется (`pending`/`running`) — возвращается ошибка `API_REQUEST_IN_PROGRESS` с `details.state="pending"|"running"` без повторного запуска; retry использует прежний `request_id`. Undo/Redo не делает завершённый request новым и не откатывает журнал идемпотентности; механизм хранения журнала должен это гарантировать (проверка P-03/P-08).
- Журнал ограничен (LRU/TTL, например последние 1000 записей или 24 часа; точный размер конфигурируется) и хранится в служебных метаданных проекта/сессии, не входит в доменную ревизию и `content_hash`.
- Все mutating commands выполняются последовательно через единую очередь. Query-операции могут выполняться параллельно только при отсутствии конфликтов/мутаций; SketchUp API остаётся главным потоком, гарантии потокобезопасности не предполагаются без проверки (RISK-15/P-08).
- Долгие операции имеют состояния `pending`, `running`, `completed`, `failed`; progress/status передаются событиями (`operation.progress`, `operation.completed`, `operation.failed`).
- UI timeout не означает отмену начатой Ruby Operation: Ruby-операция может завершиться, результат должен быть получен через события/повтор с тем же `request_id`. Timeout на JS — только уведомление UI.
- Retry использует прежний `request_id`, чтобы не создавать дубликаты.

## 8. Валидация, безопасность, инвалидация и DRC

- Bridge/API валидирует типы, обязательные поля, диапазоны, размеры строк/массивов, размер payload, UUID-формат и принадлежность проекта.
- Ruby не исполняет произвольный код из JS; только allowlist методов.
- Изменение Route/Segment/CableRun/ConduitRun/Circuit/ComponentInstance/Terminal инвалидирует только зависимые расчёты, документы и DRC через version stamps/dependency tracking; query не мутирует модель.
- DRC пересчитывается после изменений проекта; findings содержат `rule_code`, `severity`, `description`, `entity_refs`; DRC не изменяет проект автоматически.
- Все ошибки возвращаются по единому формату `{code, message, details}`; сообщения локализуются по locale, коды — нет.

## 9. Технические ограничения и непроверенные риски

Контракты фиксируют требуемое поведение, но не подтверждают его реализуемость без прототипов: AttributeDictionary/chunking (P-02/P-10), Operation/abort/Undo/Redo (P-03/P-07), persistent_id/instance_path/Save As (P-04), atomic sidecar writes/JSON/hash (P-05), HtmlDialog bridge payload/lifecycle/queue (P-08), catalog components (P-09), performance (P-10), XLSX dependency (P-11), localization (P-12). Статусы RISK-01…RISK-20 — **Unverified** до практических результатов.
