# Domain Data Model

Версия: Phase 0.7 consolidated. Нормативные источники: ADR-015–ADR-018 (Accepted — Mandatory for v1.0), решения архитектора Q-01–Q-25 (RESOLVED), `architecture.md`, `storage_spec.md`, `api_contracts.md`, `geometry_spec.md`.

## 1. Принципы

- SKP является авторитетным источником состояния проекта. JSON — переносимый snapshot, не второй источник истины.
- Каждая самостоятельно идентифицированная логическая проектная сущность имеет UUID; функциональные специализации `Device`/`ProtectionDevice` используют UUID базового `ComponentInstance` и не создают второй UUID. UUID генерируется Ruby и не меняется при перемещении/редактировании объекта.
- `persistent_id` SketchUp — только техническая ссылка на геометрию; не использовать как бизнес-идентичность.
- Доменная геометрия и размеры хранятся в миллиметрах. Внутренние единицы SketchUp конвертируются adapter-слоем.
- Вычисляемые величины (длины, площади, нагрузки, итоги) не являются независимым источником истины. Допускается кэш с правилами инвалидации.
- Проектные экземпляры хранят snapshot критичных характеристик каталога на момент размещения/явного обновления. Изменение каталога не меняет существующие экземпляры автоматически.
- Удаление выполняется через tombstone для всех доменных сущностей. UUID не уничтожается; физическое удаление — только контролируемый purge.
- Каждая сущность принадлежит ровно одному модулю-владельцу. Другие модули изменяют её только через Application Services владельца.
- Device и ProtectionDevice — функциональные специализации `ComponentInstance`, а не отдельные сущности с собственным UUID.
- Zone и Space не объединяются; связь между ними — N:M через `ZoneSpace`.

## 2. Общий конверт записи и жизненный цикл

Все самостоятельно идентифицированные доменные записи, кроме Project (использует `project_uuid`), имеют общий конверт. Функциональные специализации `Device` и `ProtectionDevice` не вводят новых UUID: `Device` — проекция `ComponentInstance`, а запись специализации `ProtectionDevice` (если хранится отдельно) использует `instance_uuid`, равный `ComponentInstance.entity_uuid`, и не имеет собственного независимого `entity_uuid`:

```json
{
  "project_uuid": "5f4e3d2c-1b0a-4f9e-8d7c-6b5a49382716",
  "entity_uuid": "7c8f2b1e-3a4d-4e5f-9a10-112233445566",
  "entity_type": "component_instance",
  "schema_version": 1,
  "revision": 42,
  "created_at": "2026-12-26T10:00:00Z",
  "updated_at": "2026-12-26T10:10:00Z",
  "deleted": false,
  "deleted_at": null,
  "deleted_revision": null
}
```

Правила:
- `project_uuid` — UUID проекта-владельца записи; все ссылки и записи строго ограничены одним проектом. `Project` использует `project_uuid` как собственную идентичность и не дублирует `entity_uuid`.
- `entity_uuid` — стабильный UUID сущности (UUID v4, нижний регистр, строковое представление). Ссылки на другие сущности имеют вид `<target>_uuid` (например `space_uuid`, `circuit_uuid`, `instance_uuid`). UUID генерируется Ruby и не меняется при перемещении/редактировании.
- `schema_version` — версия логической схемы данных; не зависит от `api_version` bridge.
- `revision` — значение проектной ревизии, при которой запись последний раз изменялась. Авторитетна Revision проекта (`Project.revision`).
- `created_at` — момент создания записи; после создания не изменяется.
- `updated_at` — момент последнего изменения записи (включая tombstone-переход и восстановление через Undo).
- `deleted`, `deleted_at`, `deleted_revision` — tombstone-поля (Q-12).
- Валидный активный статус: `deleted=false`, `deleted_at=null`, `deleted_revision=null`.
- Tombstone: `deleted=true`, `deleted_at` — UTC ISO-8601, `deleted_revision` — ревизия, в которой выполнено удаление.
- Восстановление через Undo/явную команду делает запись активной, не меняет UUID и создаёт новую ревизию.
- Все временные метки — UTC ISO-8601 (`created_at`, `updated_at`, `deleted_at`).
- `properties` — только JSON-compatible расширяемый map, валидируемый схемой конкретного типа/версии; он не заменяет типизированные поля, идентичность и ссылки между сущностями. Изменение схемы `properties` выполняется через `schema_version`/миграцию.
- `project_uuid`/`entity_uuid` относятся к доменным/проектным полям; `request_id` и `api_version` — к API-конверту; эти пространства имён не смешиваются.

### 2.1 Project

`Project` — корневая сущность проекта:

- `project_uuid`
- `schema_version`
- `revision` — монотонно возрастающая проектная ревизия (никогда не уменьшается)
- `created_at`
- `updated_at`
- `app_version`
- `locale` — язык проекта: `ru | uk | en`
- `units` — внутренние единицы `mm`; параметры отображения хранятся отдельно в settings
- `active_standards_profile_uuid`
- `origin_mm` — `{x, y, z}` начало координат проекта
- `axes` — описание осей проекта (value object)
- `settings` — типизированные проектные настройки
- служебные storage-поля (`saved_at`, sync state, manifest) описаны в `storage_spec.md` и не являются пользовательскими командами

Правила revision/timestamps (Q-11, Q-25):
- Каждая успешно завершённая пользовательская операция, изменяющая данные проекта, создаёт новую ревизию.
- Undo и Redo также создают новые ревизии и обновляют `updated_at`.
- Ошибка/abort не увеличивает ревизию и не меняет `updated_at`.
- Открытие/просмотр модели, выбор объектов, смена UI-языка не увеличивают `revision` и не меняют `updated_at`.
- Внешнее изменение только JSON snapshot не меняет `revision` или `updated_at` в SKP.
- `created_at` устанавливается один раз при создании проекта.
- `updated_at` изменяется после каждой успешно завершённой пользовательской операции, изменившей данные проекта, включая Undo/Redo.
- `saved_at` изменяется только после успешного сохранения SKP.
- Наблюдатели SketchUp сами не создают ревизии; они только обнаруживают изменения и передают их в контролируемый механизм обработки.
- Механизм обнаружения Undo/Redo и сохранения монотонности ревизии при откате SketchUp Operation требует практической проверки (RISK-03, RISK-04, прототипы P-03/P-07). Контракт выше обязателен; конкретная реализация без прототипа не подтверждена.

## 3. Пространственная модель

Структура: `Project → Building → Floor → Zone / Space` (ADR-018).

### Building
- `entity_uuid`, `name`, `description`, `properties`

### Floor
- `entity_uuid`, `building_uuid`, `name`, `elevation_mm`, `sort_order`, `properties`

### Zone
- `entity_uuid`, `floor_uuid`, `name`, `zone_type`, `properties`
- `zone_type` — свободный/расширяемый тип (например, functional, fire, electrical)

### Space
- `entity_uuid`, `floor_uuid`, `name`, `number`, `purpose`, `area_m2` (вычисляемое/кэшируемое), `properties`
- `area_m2` не является независимым источником истины; пересчитывается из геометрии/контура с инвалидацией.

### ZoneSpace
Явная связующая сущность N:M между Zone и Space (Q-04):
- `entity_uuid`, `zone_uuid`, `space_uuid`, `properties`
- Уникальность активной пары `(zone_uuid, space_uuid)`.
- Zone и Space в одной записи ZoneSpace обязаны принадлежать одному Floor.

Правила привязки:
- Building принадлежит Project; Floor принадлежит Building; Zone и Space принадлежат Floor.
- Zone и Space связаны только через ZoneSpace; запрещено встраивать Zone в Space одной ссылкой.
- `ComponentInstance` может принадлежать **одному** Space (`space_uuid`), привязка необязательна для временных/ещё не размещённых объектов.
- `floor_uuid` в `ComponentInstance` не хранится; Floor выводится через Space, если Space задан. Для пространственных проверок без Space используется только явное местоположение/проектная привязка, но не дублирующий `floor_uuid`.

## 4. Каталог, определения, экземпляры и терминалы

### ComponentDefinition (Catalog module)
Технический шаблон компонента, не путать с `Sketchup::ComponentDefinition`:
- `entity_uuid`
- `definition_key` — стабильный технический код в каталоге
- `name`, `category`
- `definition_version`
- `dimensions_mm`
- `terminal_templates` — массив шаблонов клемм:
  - `template_id`, `code`, `name`, `function`, `position_mm`, `direction`, `rated_voltage_v`, `rated_current_a`, `max_conductor_mm2`
- `default_properties`
- `geometry_asset` — ссылка на геометрический ассет/описание представления
- `symbol_asset`
- `properties`

`Sketchup::ComponentDefinition` — только геометрическое представление. Источник электрических характеристик — доменная запись `ComponentDefinition` и snapshot экземпляра.

### CatalogItem (Catalog module)
Позиция производителя/поставщика:
- `entity_uuid`
- `catalog_key`
- `manufacturer` (может отсутствовать для пользовательских компонентов)
- `model` (может отсутствовать)
- `version`
- `category`
- `component_definition_uuid` (необязательно)
- `properties`
- `geometry_asset`, `symbol_asset`
- `standards_refs`

Правила:
- Каталог имеет собственную версию (версия каталога хранится в метаданных каталога/проекта).
- Размещение `ComponentInstance` без `CatalogItem` разрешено (пользовательские компоненты без производителя).
- Изменение `CatalogItem` или `ComponentDefinition` не изменяет автоматически существующие экземпляры.
- Обновление экземпляров — только явная процедура с обновлением snapshot.
- Поддерживаются импорт/экспорт каталога.

### ComponentInstance (Component module)
Размещённый экземпляр и единственный владелец идентичности физического объекта:
- `entity_uuid` (UUID экземпляра; принадлежит только Instance)
- `definition_uuid`
- `catalog_item_uuid` (nullable)
- `space_uuid` (nullable; не более одного Space)
- `functional_role` — специализация: `socket`, `switch`, `luminaire`, `panel`, `protection_device`, `junction`, `other`
- `position_mm` — `{x, y, z}` в координатах проекта (мм)
- `rotation` — value object кватерниона `{x, y, z, w}` (без неоднозначности Euler)
- `mounting_surface` — `wall | floor | ceiling | other | unset`
- `mounting_height_mm` (nullable для несмонтированных)
- `properties`
- `catalog_snapshot`:
  - `definition_version`, `catalog_item_version` (nullable), `captured_at`
  - `critical_properties` (характеристики, влияющие на расчёт/документацию)
- `geometry_ref` (опционально; ссылка на геометрическую проекцию, см. `geometry_spec.md`; может храниться в отдельном индексе geometry refs)

Правила:
- UUID размещённого объекта принадлежит `ComponentInstance`; `Device` не имеет собственного UUID и отдельной записи-дубликата.
- `Device` — функциональная специализация `ComponentInstance` (например, `functional_role=socket/switch/luminaire`), представление/проекция для UI и расчётов.
- Геометрия SketchUp — представление экземпляра; она не является источником электрических характеристик.
- `ComponentDefinition` может иметь много `ComponentInstance`; экземпляр обязан ссылаться на существующее определение.
- Перемещение/поворот меняет геометрическую проекцию и позиционные поля, но не UUID.

### Terminal (Component module)
Конкретная клемма экземпляра, созданная на основе шаблона клемм `ComponentDefinition`:
- `entity_uuid`
- `instance_uuid`
- `template_id`
- `code`, `name`
- `function` — `line | neutral | pe | control | communication | other`
- `position_mm` (локальная позиция относительно экземпляра)
- `direction` — value object/orientation
- `rated_voltage_v`, `rated_current_a`, `max_conductor_mm2`
- `properties`

Правила:
- Терминал принадлежит ровно одному `ComponentInstance`.
- `(instance_uuid, code)` уникально среди активных терминалов.
- Терминалы создаются по `terminal_templates` определения; ручное добавление допускается только явной командой с фиксацией template/reference.

### ProtectionDevice (Electrical module; специализация ComponentInstance)
Функциональная специализация экземпляра, **без отдельного UUID физического устройства**:
- `instance_uuid` — совпадает с `ComponentInstance.entity_uuid` (общая идентичность)
- `panel_uuid` — щит, которому принадлежит аппарат защиты
- `rated_current_a`
- `poles` — число полюсов
- `characteristic` — например `B | C | D`
- `breaking_capacity_ka`
- `properties`

Правила:
- Один многополюсный автомат — один `ComponentInstance`/один `ProtectionDevice` с `poles > 1`.
- Запись `ProtectionDevice` не создаёт второй UUID и не является отдельной физической сущностью: ключ специализации — `instance_uuid` (совпадает с `ComponentInstance.entity_uuid`). Electrical module владеет электрическими полями и инвариантами, Component module — базовым экземпляром, терминалами, геометрией и жизненным циклом.
- Создание физического экземпляра выполняется через `ComponentService`; назначение/изменение роли `protection_device` и электрических атрибутов — через `ElectricalService` с соблюдением ownership.

## 5. Электрическая модель

### Circuit (Electrical module)
- `entity_uuid`
- `name`, `description`
- `voltage_v`
- `phases` — `1 | 3`
- `frequency_hz`
- `properties`

Правила:
- Один `Circuit` может включать несколько `CableRun`; `CableRun.circuit_uuid` nullable (Q-06).
- `Circuit` не содержит дублирующих `panel_uuid`, `protection_ref`, `cable_spec_id` (Q-08).
- `load_summary` — вычисляемая величина через CalculationService, не хранится как независимый источник истины.
- Принадлежность устройств/терминалов цепи определяется через `Terminal` и `ElectricalConnection` (Q-07). В `ComponentInstance` нет `circuit_uuid`.
- `CircuitService.assign_device()` не является основным механизмом подключения и удаляется из контракта.

### ElectricalPanel (Electrical module)
- `entity_uuid`
- `name`
- `component_instance_uuid` (nullable; геометрическое представление щита как экземпляра)
- `space_uuid` (nullable; местоположение)
- `properties`

### PanelCircuitLink (Electrical module)
Явная связь ElectricalPanel — Circuit:
- `entity_uuid`, `panel_uuid`, `circuit_uuid`, `properties`
- Один активный ElectricalPanel содержит много Circuit; каждый активный Circuit имеет ровно одну активную связь с ElectricalPanel.
- Уникальность активной пары `(panel_uuid, circuit_uuid)` и активного Circuit.

### CircuitProtectionLink (Electrical module)
Явная связь Circuit — основной ProtectionDevice:
- `entity_uuid`, `circuit_uuid`, `protection_instance_uuid`, `is_main` (для v1.0 всегда `true`), `properties`
- Одна Circuit имеет ровно один основной защитный аппарат (`ProtectionDevice`); несколько полюсов — свойство одного аппарата, не несколько CircuitProtectionLink.
- ProtectionDevice принадлежит ElectricalPanel (`ProtectionDevice.panel_uuid`); панель защиты обязана совпадать с панелью цепи (инвариант).
- Уникальность активной связи по `circuit_uuid`; уникальность активной связи по `protection_instance_uuid` для основного назначения (один аппарат не может быть основным для нескольких цепей в v1.0).

### ElectricalConnection (Connection module)
Физическая электрическая связь между клеммами; не заменяет ControlConnection:
- `entity_uuid`
- `from_terminal_uuid`
- `to_terminal_uuid`
- `circuit_uuid` (nullable, пока связь не назначена цепи; при назначении определяет принадлежность цепи через Terminal + ElectricalConnection)
- `cable_core_uuid` (nullable; детали назначения жил не считаются окончательно утверждёнными — Q-06)
- `properties`

### ControlConnection (Connection module)
Логическая связь управления:
- `entity_uuid`
- `from_terminal_uuid`
- `to_terminal_uuid`
- `control_role` — `switch_leg | traveler | dimmer_control | relay_control | group_control | other`
- `controlled_circuit_uuid` (nullable)
- `properties`

Правила:
- ControlConnection не создаёт ElectricalConnection автоматически; ElectricalConnection не создаёт ControlConnection автоматически.
- Проходные, перекрёстные и многопостовые выключатели моделируются через `ComponentDefinition` (терминалы и их шаблоны), `Terminal` и связи между терминалами, без отдельных сущностей для каждого типа выключателя.

### StandardsProfile (Standards module)
- `entity_uuid`
- `profile_key`
- `version`
- `name`, `description`
- `rules` — версионируемый набор правил DRC
- `source_refs`
- `properties`

Правила:
- Проект имеет один активный `StandardsProfile` (`Project.active_standards_profile_uuid`).
- Профиль версионирован; украинский профиль является профилем по умолчанию; поддерживаются расширяемые национальные/международные профили.
- DRC Engine отделён от доменной модели, не изменяет проект автоматически.
- Findings DRC: `rule_code`, `severity`, `description`, ссылки на затронутые сущности (`entity_uuid`/`entity_refs`). DRC пересчитывается после изменений проекта.

## 6. Маршрутизация и физическая прокладка

### Route / Node / Segment (Routing module)
`Route`:
- `entity_uuid`, `name`, `purpose`, `properties`

`Node`:
- `entity_uuid`, `position_mm`, `kind` — `endpoint | junction | bend | transition | panel_entry`, `properties`

`Segment`:
- `entity_uuid`, `route_uuid`, `start_node_uuid`, `end_node_uuid`
- `geometry` — упорядоченная полилиния в мм (или ссылка на форму в геометрии проекта)
- `installation_method` (по умолчанию способ прокладки сегмента)
- `properties`
- `length_mm` — вычисляется из геометрии (кэш с проверкой/инвалидацией)

Правила:
- `Route` — логический путь; один Route содержит несколько Segment.
- Segment принадлежит ровно одному Route; `start_node_uuid != end_node_uuid`; оба Node существуют в проекте.
- Геометрия Segment непрерывна: начальная/конечная точки совпадают с координатами соответствующих Node в допуске.
- Node может быть общим для нескольких Route/Segment; слияние/разделение — явными командами RoutingService.

### CableRun / CableCore (Cable module)
`CableRun` — физический кабель:
- `entity_uuid`
- `circuit_uuid` (nullable; максимум одна Circuit)
- `catalog_item_uuid` (nullable)
- `designation`, `cable_type`, `cores_count`, `nominal_cross_section_mm2`
- `catalog_snapshot`
- `properties`
- `length_mm` — вычисляется из участков прокладки и запасов; не является независимым источником истины

`CableCore` — жила кабеля (архитектурная поддержка кабелей с жилами разных цепей, Q-06):
- `entity_uuid`
- `cable_run_uuid`
- `core_index`
- `cross_section_mm2`, `color`
- `circuit_uuid` (nullable; детали назначения жил не считаются окончательно определёнными)
- `properties`

Правила:
- Один CableRun относится максимум к одной Circuit; привязка к Circuit необязательна на этапе проектирования.
- CableRun может проходить через несколько ConduitRun и иметь участки без оболочки.
- CableRun может использоваться несколькими Route через участки прокладки.
- Длина CableRun и ConduitRun рассчитываются раздельно (ADR-015).

### ConduitRun (Cable module)
Физическая оболочка/гофра/труба/кабельный канал:
- `entity_uuid`
- `catalog_item_uuid` (nullable)
- `conduit_kind` — `corrugated_pipe | pipe | cable_channel`
- `diameter_mm`, `material`
- `route_spans` — упорядоченный список `RouteSpan` (участки трассы, которые занимает оболочка; границы не обязаны совпадать с Route/Segment)
- `catalog_snapshot`
- `properties`
- `length_mm` — вычисляется отдельно от CableRun

### CableInstallationSection (Cable module; рабочее название связующей сущности)
Q-05 допускает связующую сущность для участков прокладки; название `CableInstallationSection` не является отдельно утверждённым ADR-термином, но структура ниже используется как рабочий контракт:
- `entity_uuid`
- `cable_run_uuid`
- `route_uuid`
- `route_span` — `RouteSpan` (может покрывать часть Segment/Route)
- `conduit_run_uuid` (nullable; участок без оболочки)
- `installation_method` — `conduit | cable_channel | embedded | open | surface | other`
- `properties`

`RouteSpan` — value object (без собственного UUID):
- `route_uuid`
- `start_segment_uuid`, `start_offset_mm`
- `end_segment_uuid`, `end_offset_mm`
- Границы участка могут не совпадать с границами Segment/Route.

Правила:
- Связь кабеля с оболочкой определяется на конкретном участке прокладки (`CableInstallationSection.conduit_run_uuid`), а не глобальной ссылкой CableRun→ConduitRun.
- Один CableRun может проходить через несколько ConduitRun и участки без оболочки; одна ConduitRun может содержать несколько CableRun.
- Границы Route, Segment, CableRun, ConduitRun и участков установки не обязаны совпадать.
- Один участок installation section относится к одному CableRun и одной Route; ConduitRun ссылается на свой набор RouteSpan.

## 7. Связи и кардинальности

| Связь | Кардинальность | Владелец/примечание |
|---|---|---|
| Project → Building | 1—N | Spatial |
| Building → Floor | 1—N | Spatial |
| Floor → Zone | 1—N | Spatial |
| Floor → Space | 1—N | Spatial |
| Zone ↔ Space | N:M через ZoneSpace | Spatial; только в пределах одного Floor |
| Space → ComponentInstance | 1—0..N | Component; ComponentInstance.space_uuid nullable |
| CatalogItem ↔ ComponentDefinition | 0..1—0..N | Catalog; определение может существовать без CatalogItem |
| ComponentDefinition → ComponentInstance | 1—N | Component |
| ComponentInstance → Terminal | 1—N | Component |
| ComponentInstance → ProtectionDevice | 1—0..1 (та же entity_uuid) | Electrical specialization + Component base |
| ElectricalPanel → PanelCircuitLink → Circuit | 1—N; Circuit ровно в одном щите | Electrical |
| Circuit → CircuitProtectionLink → ProtectionDevice | 1—1 main; один аппарат — основным для одной цепи | Electrical |
| Circuit → CableRun | 1—N; CableRun 0..1 Circuit | Cable (ссылка на Circuit) |
| CableRun → CableCore | 1—N | Cable |
| CableRun → CableInstallationSection | 1—N | Cable |
| CableInstallationSection → ConduitRun | N—0..1 (nullable) | Cable |
| ConduitRun ↔ CableRun | N:M через CableInstallationSection | Cable; без глобальной привязки |
| Route → Segment | 1—N | Routing |
| Segment → Node (start/end) | N—1 дважды | Routing |
| Route ↔ CableRun | N:M через CableInstallationSection/RouteSpan | Cable/Routing; Route используется несколькими CableRun |
| ConduitRun ↔ Route | N:M через RouteSpan | Cable/Routing; границы произвольны |
| Terminal ↔ ElectricalConnection | 1—N с ролями from/to; связь ровно между двумя разными терминалами | Connection |
| Terminal ↔ ControlConnection | 1—N с ролями from/to | Connection |
| Circuit → ElectricalConnection | 1—0..N (ElectricalConnection.circuit_uuid nullable) | Connection; членство в цепи через Terminal + ElectricalConnection |
| Circuit → ControlConnection | 1—0..N (controlled_circuit_uuid nullable) | Connection |
| Project → StandardsProfile | проект имеет один активный профиль | Project/Standards |

## 8. Модульное владение (Q-18)

| Модуль | Сущности-владельцы |
|---|---|
| Project | Project |
| Spatial | Building, Floor, Zone, Space, ZoneSpace |
| Catalog | ComponentDefinition, CatalogItem |
| Component | ComponentInstance, Terminal (включая функциональные специализации Device) |
| Electrical | Circuit, ElectricalPanel, ProtectionDevice (электрическая специализация), PanelCircuitLink, CircuitProtectionLink |
| Routing | Route, Segment, Node |
| Cable | CableRun, CableCore, ConduitRun, CableInstallationSection |
| Connection | ElectricalConnection, ControlConnection |
| Standards | StandardsProfile (профили правил); DRC findings — вычисляемый результат Validation/DRC, не мутирующая доменная сущность |

Согласование ProtectionDevice: базовый физический экземпляр и UUID принадлежат `ComponentInstance` (Component). Electrical module owns электрические атрибуты/инварианты ProtectionDevice через ту же entity_uuid (`instance_uuid`), не создаёт вторую физическую сущность/UUID; отдельная запись специализации допустима только с тем же ключом идентичности. Electrical не изменяет базовые поля ComponentInstance напрямую, а использует Application Services владельца (ComponentService) или координированную команду.

## 9. Инварианты доменной модели

| ID | Инвариант | Контроль |
|---|---|---|
| INV-01 | Каждая логическая проектная сущность имеет UUID; `persistent_id` не является идентичностью. | Domain + repository |
| INV-02 | UUID уникален в проекте; ссылки не выходят за пределы проекта. | Repository/Application |
| INV-03 | Удаление всех сущностей выполняется через tombstone; UUID не уничтожается; purge только явной командой. | Domain/Storage |
| INV-04 | Building принадлежит Project; Floor — Building; Zone и Space — Floor. | Spatial |
| INV-05 | ZoneSpace связывает только Zone и Space одного Floor; активная пара уникальна. | Spatial |
| INV-06 | ComponentInstance.space_uuid — 0..1 существующий Space; `floor_uuid` отсутствует. | Spatial/Component |
| INV-07 | Device — специализация ComponentInstance без отдельного UUID; `device_uuid` не существует. | Component |
| INV-08 | ProtectionDevice разделяет entity_uuid с ComponentInstance; не создаёт физический UUID-дубль. | Electrical/Component |
| INV-09 | ComponentInstance ссылается на существующий ComponentDefinition; CatalogItem опционален. | Component/Catalog |
| INV-10 | Изменение CatalogItem/ComponentDefinition не меняет snapshot существующих экземпляров автоматически. | Catalog/Component |
| INV-11 | Terminal принадлежит одному ComponentInstance; `(instance_uuid, code)` уникально; терминал соответствует шаблону определения. | Component |
| INV-12 | ElectricalConnection/ControlConnection связывают ровно два различных существующих терминала; роли from/to заданы. | Connection |
| INV-13 | ControlConnection и ElectricalConnection не создают друг друга автоматически. | Connection |
| INV-14 | Членство устройства/терминала в Circuit определяется через Terminal + ElectricalConnection; `ComponentInstance.circuit_uuid` запрещён. | Connection/Electrical |
| INV-15 | Circuit не содержит дублирующих `panel_uuid`, `protection_ref`, `cable_spec_id`. | Electrical |
| INV-16 | Каждый активный Circuit имеет ровно одну активную связь с ElectricalPanel и ровно один основной ProtectionDevice. | Electrical |
| INV-17 | ProtectionDevice и его Circuit принадлежат одному ElectricalPanel; многополюсный аппарат — один экземпляр. | Electrical |
| INV-18 | CableRun относится максимум к одной Circuit (может быть без цепи); CableCore может быть назначена иной цепи согласно Q-06. | Cable/Electrical |
| INV-19 | CableRun может проходить через несколько ConduitRun и участки без оболочки; связь с оболочкой определяется на CableInstallationSection. | Cable |
| INV-20 | Границы Route, Segment, CableRun, ConduitRun и участков могут не совпадать; RouteSpan может быть частичным. | Routing/Cable |
| INV-21 | Длины CableRun и ConduitRun рассчитываются раздельно и не являются независимым источником истины. | Calculations |
| INV-22 | Segment принадлежит одному Route; start/end Node различаются и существуют; точки геометрии согласованы с Node в допуске. | Routing |
| INV-23 | Route может использоваться несколькими CableRun; CableRun может проходить по нескольким Route через участки. | Routing/Cable |
| INV-24 | ElectricalPanel, Circuit, ProtectionDevice связи хранятся явно через link-сущности; удаление и изменения не ломают ссылки. | Electrical |
| INV-25 | Проект имеет один активный StandardsProfile; профиль версионирован; DRC не мутирует проект. | Project/Standards/Validation |
| INV-26 | `Project.revision` монотонно растёт; каждая успешная изменяющая операция, включая Undo/Redo, создаёт новую ревизию; abort/ошибка не создаёт ревизию. | Application/Storage |
| INV-27 | `created_at` проекта неизменяем; `updated_at` меняется после успешных изменяющих операций (включая Undo/Redo); `saved_at` меняется только после успешного сохранения SKP; open/view не меняют revision/updated_at. | Storage/Project |
| INV-28 | Tombstone: `deleted=true` с `deleted_at` и `deleted_revision`; старый JSON snapshot не восстанавливает удалённую сущность; Undo deletion восстанавливает запись и создаёт новую ревизию. | Storage/Domain |
| INV-29 | Изменение только внешнего JSON не меняет SKP revision/updated_at; внешние файловые операции не выполняются внутри SketchUp Operation. | Storage/Application |
| INV-30 | Геометрические ссылки (`persistent_id`, `instance_path`) не являются бизнес-идентичностью; при потере/повреждении геометрии reconciliation не удаляет доменные данные и не создаёт дубликаты молча. | Geometry |
| INV-31 | Активные ссылки не указывают на tombstone-сущности; каскадное физическое удаление запрещено, очистка зависимых связей — явная команда/DRC-проверка. | Domain/Application |
| INV-32 | `properties` JSON-compatible и валидируется схемой типа; `project_uuid`/`entity_uuid` не смешиваются с API-полями `request_id`/`api_version`. | Domain/API |

## 10. Перечисления и value objects

Наборы значений v1.0 (расширение — через новую `schema_version`, без переименования существующих internal IDs):
- `locale`: `ru | uk | en`
- `mounting_surface`: `wall | floor | ceiling | other | unset`
- `terminal_function`: `line | neutral | pe | control | communication | other`
- `control_role`: `switch_leg | traveler | dimmer_control | relay_control | group_control | other`
- `installation_method`: `conduit | cable_channel | embedded | open | surface | other`
- `conduit_kind`: `corrugated_pipe | pipe | cable_channel`
- `functional_role`: `socket | switch | luminaire | panel | protection_device | junction | other`
- `node_kind`: `endpoint | junction | bend | transition | panel_entry`
- `mounting_surface`, enum IDs не переводятся (internal IDs).
- Value objects: `Point3Mm {x,y,z}`, `Quaternion {x,y,z,w}`, `RouteSpan`, `CatalogSnapshot`, `GeometryReference`.

## 11. Геометрическая ссылка

Доменная сущность существует независимо от SketchUp Entity. Для связи с геометрией используется `GeometryReference` (подробно `geometry_spec.md`):
- `entity_uuid`, `entity_type`, `geometry_role`
- `model_guid`
- `entity_persistent_id`
- `instance_path`
- `transform`
- `geometry_version`

`persistent_id` — только ссылка на геометрию; при загрузке ссылки проверяются по UUID, типу, роли и принадлежности модели. UUID остаётся стабильным при перемещении/перестройке.

Ссылки на геометрию для любых доменных сущностей (включая Segment, CableRun, ConduitRun, Terminal, ElectricalPanel, Connections) хранятся в общем индексе `geometry_refs` по ключу `(entity_uuid, entity_type, geometry_role)`; дублирование одинаковых `geometry_ref` в каждой записи не требуется. `ComponentInstance.geometry_ref` — необязательная встроенная ссылка/проекция того же индекса. Геометрические ссылки не входят в доменную идентичность и не заменяют UUID.

## 12. Пример записи (ComponentInstance/Device specialization)

```json
{
  "project_uuid": "5f4e3d2c-1b0a-4f9e-8d7c-6b5a49382716",
  "entity_uuid": "7c8f2b1e-3a4d-4e5f-9a10-112233445566",
  "entity_type": "component_instance",
  "schema_version": 1,
  "revision": 4,
  "created_at": "2026-12-26T10:00:00Z",
  "updated_at": "2026-12-26T10:10:00Z",
  "deleted": false,
  "deleted_at": null,
  "deleted_revision": null,
  "definition_uuid": "2a1b3c4d-5e6f-4071-8293-a4b5c6d7e8f9",
  "catalog_item_uuid": "3b2c4d5e-6f70-4182-93a4-b5c6d7e8f9a0",
  "space_uuid": "9d8e7f6a-5b4c-4d3e-b2a1-0f9e8d7c6b5a",
  "functional_role": "socket",
  "position_mm": {"x": 1250.0, "y": 3400.0, "z": 300.0},
  "rotation": {"x": 0.0, "y": 0.0, "z": 0.0, "w": 1.0},
  "mounting_surface": "wall",
  "mounting_height_mm": 300.0,
  "properties": {},
  "catalog_snapshot": {
    "definition_version": 1,
    "catalog_item_version": "2026.1",
    "captured_at": "2026-12-26T10:00:00Z",
    "critical_properties": {"rated_current_a": 16, "rated_voltage_v": 250}
  }
}
```

Пример не содержит `device_uuid`, `floor_uuid`, `circuit_uuid` или `panel_uuid` на ComponentInstance.
