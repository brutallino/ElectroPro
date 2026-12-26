# Architecture — ElectroPro SketchUp

Версия: Phase 0.7 consolidated. Обязательные решения: ADR-015–ADR-018 (Accepted — Mandatory for v1.0) и Q-01–Q-25 (RESOLVED). Статусы ADR-001…ADR-014 зафиксированы в `adr/` и не изменяются самостоятельно.

## 1. Продуктовые рамки

ElectroPro — модульное расширение для проектирования электрических систем в SketchUp Pro 2024+ (Windows/macOS). Первая целевая область — частные жилые дома с архитектурной поддержкой коммерческих объектов.

- Backend: Ruby + SketchUp Ruby API.
- UI: HTML5/CSS3/JavaScript через `UI::HtmlDialog`.
- Доменные единицы: миллиметры; отображение и форматирование локализуются (`ru`, `uk`, `en`).
- Default standards profile: Украина; профили расширяемые.
- SKP — авторитетный источник состояния; JSON — переносимый snapshot.

## 2. Архитектурный стиль и слои

**Modular Monolith + DDD.** Единое Ruby extension с явными границами модулей и публичными Application Services. Микросервисы не применяются.

### 2.1 Presentation
- Toolbar / Commands
- HtmlDialog windows
- Device/Catalog Browser UI
- Placement and Routing tools
- Project Settings
- Reports / Export UI
- Не изменяет SketchUp model напрямую; отправляет request через Bridge и получает response/events.

### 2.2 Application
- Application Services (таблица §4)
- Command/query handlers
- Transaction manager (одна SketchUp Operation на пользовательскую команду)
- Bridge request queue, idempotency journal, validation
- DRC Engine (отделён от доменной модели, не изменяет проект)
- Calculations/Documentation/Export coordination
- Sync orchestration и state machine SKP↔JSON

### 2.3 Domain
- Entities, Value Objects, Domain Services
- Electrical rules and constraints, domain invariants
- Routing graph and connectivity
- Calculation policies
- Domain events
- Не зависит от SketchUp API, HtmlDialog, файловой системы, JSON/SKP репозиториев.

### 2.4 Infrastructure
- SketchUp API adapters (entities, transforms, raycast, observers/geometry)
- SKP repository / AttributeDictionary persistence + manifest/chunks
- JSON serializer/snapshot storage + atomic write/backup
- Geometry adapters
- Catalog repositories
- Logging and diagnostics
- Localization resource loading

## 3. Обязательные архитектурные решения доменной модели v1.0

1. **ADR-015 (Mandatory)** — `Route / Segment / Node` (логическая трасса) отделены от `CableRun / ConduitRun` (физическая прокладка). CableRun может проходить через несколько ConduitRun и участки без оболочки; ConduitRun может содержать несколько CableRun; границы не обязаны совпадать; связь кабеля с оболочкой определяется на участке прокладки (`CableInstallationSection`, рабочее название); расчёты длин раздельные.
2. **ADR-016 (Mandatory)** — `Terminal`, `ElectricalConnection` и `ControlConnection` — отдельные сущности; электрические и управляющие связи не смешиваются; проходные/перекрёстные/многопостовые схемы моделируются определениями, терминалами и связями.
3. **ADR-017 / Q-03** — `ComponentDefinition` (технический шаблон), `CatalogItem` (позиция производителя/поставщика), `ComponentInstance` (размещённый экземпляр, единственный владелец UUID физического объекта), `Device` (функциональная специализация ComponentInstance без собственного UUID). Размещение без CatalogItem разрешено; каталог не меняет экземпляры автоматически.
4. **ADR-018 / Q-04** — `Project → Building → Floor → Zone / Space`; Zone и Space связаны N:M через `ZoneSpace`; ComponentInstance может принадлежать 0..1 Space; отдельного `floor_uuid` у экземпляра нет.

Дополнительно:
- Q-05/Q-06: раздельные CableRun/ConduitRun/Circuit/Route; CableRun максимум к одной Circuit (привязка необязательна); поддержка `CableCore` для жил разных цепей.
- Q-07: членство устройств в цепях определяется через Terminal + ElectricalConnection; `CircuitService.assign_device` и `circuit_uuid` на ComponentInstance запрещены.
- Q-08: `ElectricalPanel`, `Circuit`, `ProtectionDevice` — отдельные сущности/роли; один щит содержит много цепей; одна цепь имеет один основной защитный аппарат; многополюсный автомат — один экземпляр; ProtectionDevice — специализация ComponentInstance без отдельного UUID; связи явные, без `panel_uuid`/`protection_ref` в Circuit.
- Q-19: один активный версионированный StandardsProfile у проекта; DRC Engine отделён и не изменяет проект.
- Q-24: одна помеченная/версионированная группа `ElectroPro_Root`; reconciliation без молчаливого удаления доменных данных/дубликатов.

Изменение этих решений требует отдельного ADR и явного согласования; самостоятельный пересмотр запрещён.

## 4. Модули, владельцы и Application Services (Q-18)

Каждая доменная сущность принадлежит ровно одному модулю. Модуль-владелец отвечает за создание, изменение, удаление и инварианты; другие модули используют только Application Services владельца.

| Модуль | Ответственность / сущности-владельцы | Application Service |
|---|---|---|
| Project | Project, настройки, ревизии, active standards profile | `ProjectService` |
| Spatial | Building, Floor, Zone, Space, ZoneSpace | `SpatialService` |
| Catalog | ComponentDefinition, CatalogItem, каталог и его версии | `CatalogService` |
| Component | ComponentInstance (включая Device), Terminal; базовая идентичность/геометрия экземпляра | `ComponentService` |
| Electrical | Circuit, ElectricalPanel, ProtectionDevice (электрические атрибуты/инварианты), PanelCircuitLink, CircuitProtectionLink | `ElectricalService` |
| Routing | Route, Segment, Node | `RoutingService` |
| Cable | CableRun, CableCore, ConduitRun, CableInstallationSection | `CableService` |
| Connection | ElectricalConnection, ControlConnection | `ConnectionService` |
| Standards | StandardsProfile и версионируемые правила | `StandardsService` |
| Validation | DRC Engine и findings (вычисляемые), связь со StandardsProfile | `DRCService` |
| Calculations | Длины кабеля/оболочки, материалы, нагрузки, инвалидация | `CalculationService` |
| Documentation | Кабельные журналы, ведомости, спецификации (queries) | `DocumentationService` |
| Export | CSV/XLSX export (отдельный Export Module) | `ExportService` |
| Storage/Sync | SKP persistence, JSON snapshot, manifest, sync state, backup/restore, idempotency journal infrastructure | `StorageService` |
| Localization | RU/UK/EN ресурсы, форматирование, плюрализация | `LocalizationService` |
| Geometry (internal) | Геометрическая проекция доменных данных | `GeometryService` (внутренний, без публичного mutation из JS) |

Согласование `ProtectionDevice`: базовый `ComponentInstance` принадлежит Component; Electrical владеет электрическими полями/инвариантами через тот же `entity_uuid` и не создаёт дублирующую запись/физический UUID. Операции изменения проходят через Application Services владельцев в одной транзакции.

## 5. Dependency rules

- Presentation → Application через Bridge; UI не изменяет SketchUp model напрямую.
- Application оркестрирует use cases, очередь, идемпотентность и транзакции; Application Services не открывают вложенные SketchUp Operations.
- Domain не зависит от SketchUp API, HtmlDialog, файловой системы, JSON/SKP репозиториев.
- Infrastructure реализует интерфейсы репозиториев/адаптеров.
- Geometry — проекция доменных данных, не источник электрических характеристик; GeometryService вызывается только внутри command.
- Catalog definitions отделены от проектных экземпляров.
- Любое изменение проекта проходит через application command и единую transaction boundary.
- Межмодульное изменение чужих сущностей запрещено; только через Application Service владельца.
- Внешние файловые операции не выполняются внутри SketchUp Operation.

## 6. Команды, запросы, транзакции и ошибки

- Разделять commands (изменяют состояние) и queries (только читают).
- Примеры commands: `components.create_instance`, `components.move_instance`, `routing.create_route`, `electrical.create_circuit`, `connections.connect_terminals`, `cable.create_cable_run`.
- Примеры queries: `project.get_summary`, `components.list_devices`, `routing.get_route_details`, `documentation.get_bill_of_materials`.
- Одна пользовательская команда = одна SketchUp Operation; внутренние сервисы не открывают вложенные operations; ошибка → abort; успех → commit; revision/updated_at обновляются по Q-11/Q-25. Внешняя persistence выполняется отдельно после commit (Q-15).
- Идемпотентность, последовательная очередь мутаций, состояния долгих операций и timeout-семантика — `api_contracts.md` §7 и `bridge_spec.md` §5.
- Единый формат ошибок: `{code, message, details}` с каталогом стабильных машинных кодов; локализуемый `message`, внутренние коды не переводятся.

## 7. Хранение, синхронизация и геометрия

- SKP хранит доменные записи в `AttributeDictionary` раздельно (manifest/index/chunks), без гигантского JSON-атрибута (`storage_spec.md`).
- JSON snapshot — единая логическая структура, физически `manifest.json` + доменные файлы/chunks; `schema_version`, `revision`, `content_hash`, `timestamp`, tombstones, timestamps.
- State machine: `SYNCED`, `SKP_DIRTY`, `EXPORTING`, `SYNC_ERROR`; SKP всегда авторитетен; автоматический импорт более нового/конфликтного JSON запрещён; конфликт требует решения пользователя; нельзя выбирать копию только по большей revision.
- Undo/Redo согласованно восстанавливают данные и геометрию и создают новую ревизию; внешний JSON не откатывается автоматически; механизм обнаружения Undo/Redo требует прототипа.
- Геометрия: `ElectroPro_Root` (маркированная/версионированная), подгруппы Devices/Cable_Routes/Cable_3D/Connections/Annotations; reconciliation при отсутствующей/повреждённой/несогласованной геометрии; запрет молчаливых дубликатов и удаления доменных данных.

## 8. Нефункциональные требования

- Надёжное Undo/Redo для каждой пользовательской команды.
- Сохранение/восстановление после закрытия SketchUp; восстановление sync state после перезапуска.
- Валидация входящих данных Ruby bridge.
- Устойчивость к удалению/перестройке геометрии пользователем через reconciliation.
- Поддержка больших проектов без одного монолитного JSON blob; численные бюджеты производительности ожидают P-02/P-10.
- Отсутствие автоматического затирания более новой ревизии/конфликтного snapshot.
- Локализация UI, сообщений, описаний, help и отчётов RU/UK/EN.
- Минимизация влияния на исходную архитектурную модель.
- Все технические риски RISK-01…RISK-20 остаются Unverified до прототипов P-01…P-12 (`docs/validation/phase_0_7_validation_report.md`).
