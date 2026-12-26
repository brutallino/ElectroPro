# Entity Relationship Diagram (Phase 0.7 Consolidated)

Диаграмма соответствует `data_model.md` и решениям Q-01–Q-25. Все перечисленные доменные сущности имеют собственный UUID (`entity_uuid`), tombstone-поля (`deleted`, `deleted_at`, `deleted_revision`) и общий конверт записи (§2 `data_model.md`), если не указано иное. `Device` и `ProtectionDevice` — функциональные специализации `ComponentInstance` и не имеют отдельного физического UUID; `ProtectionDevice` использует тот же `entity_uuid`, что и базовый `ComponentInstance`. `RouteSpan`, `GeometryReference`, `CatalogSnapshot` — value objects/вспомогательные структуры без собственной доменной идентичности.

```mermaid
erDiagram
  PROJECT ||--o{ BUILDING : contains
  BUILDING ||--o{ FLOOR : contains
  FLOOR ||--o{ ZONE : defines
  FLOOR ||--o{ SPACE : contains
  ZONE ||--o{ ZONE_SPACE : groups
  SPACE ||--o{ ZONE_SPACE : grouped_by
  SPACE |o--o{ COMPONENT_INSTANCE : "optional location (0..1 per instance)"

  COMPONENT_DEFINITION |o--o{ CATALOG_ITEM : "referenced by (optional)"
  COMPONENT_DEFINITION ||--o{ COMPONENT_INSTANCE : instantiates
  CATALOG_ITEM |o--o{ COMPONENT_INSTANCE : "optional catalog snapshot source"
  COMPONENT_INSTANCE ||--o{ TERMINAL : exposes
  COMPONENT_INSTANCE ||--o| PROTECTION_DEVICE : "functional specialization (same entity_uuid)"

  ELECTRICAL_PANEL ||--o{ PROTECTION_DEVICE : owns_electrical
  ELECTRICAL_PANEL ||--o{ PANEL_CIRCUIT_LINK : links
  CIRCUIT ||--o| PANEL_CIRCUIT_LINK : linked_to_panel
  CIRCUIT ||--o| CIRCUIT_PROTECTION_LINK : main_protection
  PROTECTION_DEVICE ||--o| CIRCUIT_PROTECTION_LINK : protects

  CIRCUIT |o--o{ CABLE_RUN : "optional circuit membership"
  CIRCUIT |o--o{ ELECTRICAL_CONNECTION : "optional membership via connection"
  CIRCUIT |o--o{ CONTROL_CONNECTION : "controlled_circuit (optional)"

  ROUTE ||--o{ SEGMENT : consists_of
  NODE ||--o{ SEGMENT : start_node
  NODE ||--o{ SEGMENT : end_node

  CABLE_RUN ||--o{ CABLE_CORE : contains
  CABLE_RUN ||--o{ CABLE_INSTALLATION_SECTION : installed_as
  ROUTE ||--o{ CABLE_INSTALLATION_SECTION : followed_on
  CONDUIT_RUN |o--o{ CABLE_INSTALLATION_SECTION : "encloses (optional)"
  CABLE_CORE |o--o{ ELECTRICAL_CONNECTION : "optional core assignment"

  TERMINAL ||--o{ ELECTRICAL_CONNECTION : from_terminal
  TERMINAL ||--o{ ELECTRICAL_CONNECTION : to_terminal
  TERMINAL ||--o{ CONTROL_CONNECTION : from_terminal
  TERMINAL ||--o{ CONTROL_CONNECTION : to_terminal

  PROJECT ||--o| STANDARDS_PROFILE : active_profile
```

## Кардинальности и ограничения

- **Пространство:** `Building → Project`; `Floor → Building`; `Zone → Floor`; `Space → Floor`. `Zone` и `Space` связаны только через `ZoneSpace` (N:M в пределах одного Floor; активная пара уникальна). `ComponentInstance` имеет 0..1 `space_uuid`; `floor_uuid` на экземпляре отсутствует.
- **Каталог/экземпляры:** `ComponentDefinition` — технический шаблон; `CatalogItem` — необязательная позиция производителя/поставщика. `ComponentInstance` ссылается на существующий `ComponentDefinition`; `CatalogItem` опционален. Изменение каталога не меняет автоматически snapshot существующих экземпляров.
- **Терминалы:** `Terminal` принадлежит ровно одному `ComponentInstance`; создаётся по `terminal_templates` определения. `(instance_uuid, code)` уникально среди активных терминалов.
- **Электрика:** один `ElectricalPanel` содержит много `Circuit` через `PanelCircuitLink`; каждый активный `Circuit` имеет ровно одну активную связь с панелью и ровно один основной `ProtectionDevice` через `CircuitProtectionLink`. `ProtectionDevice` и его `Circuit` принадлежат одному `ElectricalPanel`. Многополюсный аппарат — один `ComponentInstance`/`ProtectionDevice` с `poles > 1`. В `Circuit` нет дублирующих `panel_uuid`, `protection_ref`, `cable_spec_id`.
- **Связи:** `ElectricalConnection` (физическая электрическая связь) и `ControlConnection` (логическое управление) раздельны; каждая связь соединяет ровно два различных существующих терминала с ролями `from`/`to`. Связи не создают друг друга автоматически. Многопостовые/проходные/перекрёстные схемы моделируются через `ComponentDefinition`/`Terminal`/связи.
- **Маршруты/кабели:** `Route` содержит `Segment`; `Segment` принадлежит ровно одному `Route`, имеет два разных существующих `Node` (`start_node_uuid`, `end_node_uuid`). `CableRun` может относиться максимум к одной `Circuit` (привязка необязательна) и проходить через несколько `ConduitRun` и участки без оболочки. `ConduitRun` может содержать несколько `CableRun`. Границы `Route`/`Segment`/`CableRun`/`ConduitRun`/участков не обязаны совпадать; связь с оболочкой определяется на `CableInstallationSection` (`conduit_run_uuid` nullable). `RouteSpan` — value object, задающий частичный участок трассы для `ConduitRun` и `CableInstallationSection`. Длины `CableRun` и `ConduitRun` рассчитываются раздельно.
- **Ядро кабеля:** `CableCore` поддерживается архитектурно для жил, относящихся к разным цепям; детали назначения жил остаются открытым техническим вопросом (Q-06) и не должны трактоваться как окончательная схема без отдельного уточнения.
- **Стандарты и DRC:** проект имеет один активный версионируемый `StandardsProfile`; `DRC_FINDING` — вычисляемый результат (`rule_code`, `severity`, `description`, `entity_refs`), не мутирующая доменная сущность и не показан как постоянная запись. DRC пересчитывается после изменений проекта.
- **Владение (Q-18):** Project → Project; Spatial → Building, Floor, Zone, Space, ZoneSpace; Catalog → ComponentDefinition, CatalogItem; Component → ComponentInstance (включая Device), Terminal; Electrical → Circuit, ElectricalPanel, ProtectionDevice (электрические атрибуты/инварианты), PanelCircuitLink, CircuitProtectionLink; Routing → Route, Segment, Node; Cable → CableRun, CableCore, ConduitRun, CableInstallationSection; Connection → ElectricalConnection, ControlConnection; Standards → StandardsProfile. Межмодульные изменения — только через Application Services владельца.
- **Удаление:** все ссылки проверяются на активность/наличие; удаление выполняется через tombstone и не уничтожает UUID. Каскадное физическое удаление запрещено; физический purge — только явная контролируемая команда.
