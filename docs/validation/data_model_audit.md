# Data Model & ER Audit — Phase 0.5

## 1. Область

Статическая проверка согласованности `data_model.md`, `uml/entity_relationships.md`, `storage_spec.md`, `api_contracts.md`, `geometry_spec.md`, ADR-012/015/016/017/018.

Обозначения: **C** — критично, **H** — высокий приоритет, **M** — средний, **L** — низкий.

## 2. Инвентаризация сущностей

| Сущность | Определена в data_model | Атрибуты в data_model | В ER | В API | Проблемы |
|---|---|---|---|---|---|
| Project | Да | Частично (`project_uuid`, schema, revision, app, locale, units, standards_profile_id, settings) | Только Project→Building | ProjectService | Нет origin/axes, created/updated, default locale/units семантики; revision ambiguous |
| Building | Да | Нет | Да | SpatialService create | Нет полей, нет update/delete/move |
| Floor | Да | Нет | Да | SpatialService create | Нет полей (elevation, order), нет lifecycle |
| Zone | Да | Нет | Да | create_zone/assign | Нет полей; противоречие кардинальности |
| Space | Да | Нет (упомянуты name, number, purpose, area) | Да | create/move | Нет полей; area — вычисляемая или хранимая? |
| Device | Да | Да (частично) | **Нет** (есть COMPONENT_INSTANCE) | DeviceService | Смешение с ComponentInstance; `floor_uuid` избыточен; `geometry_ref` без схемы; нет общих полей |
| ComponentDefinition | Да | Описание без полей | Да | CatalogService | Нет UUID/версии/immutable-правил; коллизия имён с SketchUp API |
| ComponentInstance | Да | Описание без полей | Да | CatalogService.create_instance_from_definition | Нет атрибутов; связь с Device не определена |
| Circuit | Да | Да (частично) | Да (только связи) | CircuitService | Дублирование спецификаций; нет связи с Device/Terminal; `load_summary` вычисляемый |
| Route | Да | Нет | Да | RoutingService | Нет полей, нет связи с Circuit в обе стороны |
| Segment | Да | Нет | Да | add_segment | Нет полей, ролей start/end, инвариантов геометрии |
| Node | Да | Нет | Да | NodeService | Нет полей, уникальности координат, правил слияния |
| CableRun | Да | Нет | Да | associate_cable_run | Нет жизненного цикла, спецификации, пути, связи с Circuit/Conduit |
| ConduitRun | Да | Нет | Да | **Нет операций** | Нет связи с Route/Segment, нет длины/заполнения |
| Terminal | Да | Нет | Да | ConnectionService.create_terminal | Нет полей, связи с Definition/Instance и Circuit |
| ElectricalConnection | Да | Нет | Да | connect_terminals | Нет полей, ролей, связи с Circuit/CableRun |
| ControlConnection | Да | Нет | Да | create_control_connection | Нет семантики (тип управления), ролей, связи с Circuit |
| Panel | Да | Нет | Да | PanelService | Нет полей (местоположение, тип, ввод) |
| Breaker | Да | Частично | Да | add_breaker | Нет явных полей/связи с Circuit и Panel, `protection_ref` не формализован |
| CatalogItem | Да | Да | Нет | CatalogService | Не связано с ComponentDefinition; нет версии схемы snapshot |
| StandardsProfile | **Нет** | — | Нет | Нет | Упоминается только как ID и ADR-013 |
| CatalogSnapshot | В storage как record | — | Нет | CatalogService.validate_snapshot | Нет формата/версии |
| CableSpec/ConduitSpec | Косвенно (`cable_spec_id`, categories) | — | Нет | CatalogService | Не определены как сущности |
| GeometryReference | В geometry_spec | Да (8 полей) | Нет | GeometryService | В data_model — только `geometry_ref` у Device; нет у остальных |

## 3. Расхождения ER ↔ data_model ↔ ADR

| ID | Severity | Расхождение | Источники |
|---|---|---|---|
| DM-01 | C | `Device` и `ComponentInstance` сосуществуют без иерархии/алиаса. ER связывает Space с COMPONENT_INSTANCE, data_model — Space с Device. Неясно, является ли Device подтипом Instance, или это разные сущности. | `data_model.md:31-38,76`; `uml/entity_relationships.md:10-13`; ADR-017 |
| DM-02 | C | Ключевые сущности не имеют спецификации атрибутов: Spatial, Route/Segment/Node, CableRun/ConduitRun, Terminal/Connections, Panel, Breaker, Definition/Instance. | `data_model.md:12-24,34-67` |
| DM-03 | C | `ConduitRun` не связан ни с `Route`, ни с `Segment`; невозможно определить длину гофры/трубы, заполнение и трассу. | `data_model.md:48-52,79-83`; `uml/entity_relationships.md:14-17`; ADR-015 |
| DM-04 | C | Нет связи Circuit ↔ Device/Terminal, хотя API содержит `CircuitService.assign_device`; ER не содержит Device. | `api_contracts.md:41`; `data_model.md:76-86`; ER |
| DM-05 | H | Terminal не привязан к шаблону Definition; нетterminal function/capacity/designation; ElectricalConnection/ControlConnection не имеют полей, ролей, привязки к цепи/кабельному прогону; многопостовое/проходное управление не выражается формально. | `data_model.md:54-59,78-85`; ADR-016; `api_contracts.md:42,81` |
| DM-06 | H | Дублирование источников истины: Circuit хранит `cable_spec_id`, хотя спецификация кабеля есть у CableRun; `protection_ref` не совпадает с явной связью Circuit↔Breaker; `panel_uuid` на Circuit не согласован с `Panel→Breaker→Circuit`. | `data_model.md:41,61-64,86`; `api_contracts.md:43,79` |
| DM-07 | H | Пространственные противоречия: `Zone 0—N Space` и «один основной Zone на Space»; неясно, допустимо ли несколько зон; не зафиксировано, что Zone и Space одного Floor; Device имеет и `floor_uuid`, и `space_uuid`; неясно, может ли Device быть без Space; нет полей этажа/высоты/порядка. | `data_model.md:12-24,32,75-76`; `uml/entity_relationships.md:7-10`; ADR-018; `api_contracts.md:83` |
| DM-08 | H | Общий конверт записи (`uuid`, `entity_type`, `schema_version`, `revision`, timestamps, `deleted`) показан только в примере и не применён ко всем сущностям; storage не описывает общий формат record и tombstone-записи. | `data_model.md:88-107`; `storage_spec.md:16-27,84-86` |
| DM-09 | H | Несогласованная типизация идентификаторов: UUID у части сущностей, строковые `definition_id`, `catalog_item_id`, `cable_spec_id`, `standards_profile_id`, `protection_ref`. Не определены формат UUID, область уникальности, обязательность для всех сущностей. | `data_model.md:29-67`; `AGENTS.md:50-51`; ADR-004 |
| DM-10 | H | Не определены перечисления и value objects: координаты/трансформация, mounting_surface, installation_method, terminal function, connection type, cable/conduit type, phases, standards profile, severity. | `data_model.md`, `geometry_spec.md:40-46` |
| DM-11 | H | Модель ревизий несогласована: `revision` в примере записи, `data_revision`/`parent_revision` у Project, `revision` в API meta, `schema_version` vs `storage_format_version`; не описано изменение ревизии при Undo/Redo и tombstone. | `data_model.md:29,95`; `storage_spec.md:31-42,58-74`; `api_contracts.md:15`; `bridge_spec.md:34` |
| DM-12 | H | Отсутствует формальный каталог инвариантов (см. раздел 5). | все документы |
| DM-13 | M | `geometry_ref` определён в `geometry_spec.md`, но в data_model присутствует только у Device; для Segment/CableRun/ConduitRun/Terminal/Panel не указано, где хранятся ссылки на геометрию. Формат `instance_path`, `transform`, `geometry_version` не типизирован. | `data_model.md:32`; `geometry_spec.md:26-38`; `storage_spec.md:16-25` |
| DM-14 | M | Сущности `StandardsProfile`, `CableSpec`/`ConduitSpec`, результаты расчётов/документы, `CatalogSnapshot` не определены в data_model и не отражены в storage records. | `data_model.md:29,41,66-67`; `storage_spec.md:16-25`; ADR-013 |
| DM-15 | M | Производные величины (`load_summary`, площадь Space, длины Segment/Cable/Conduit) одновременно перечислены как поля/источники без политики derived/cached/invalidation. | `data_model.md:7-8,22,41,114`; `api_contracts.md:70` |
| DM-16 | M | `properties` — нетипизированный мешок без per-entity схемы, валидации и миграции. | `data_model.md:29,32,41,67,99-104` |
| DM-17 | M | Неясны кардинальности: CableRun принадлежит ровно одной цепи? Может ли CableRun менять conduit по пути? Может ли Segment принадлежать нескольким Route? ConduitRun содержит CableRun только целиком или частично? | `data_model.md:44-52,79-83`; ER |
| DM-18 | M | Tombstone: нет правил удаления связей, каскадов, восстановления, очистки и отображения удалённых сущностей в индексах/манифесте. | `data_model.md:10`; `storage_spec.md:84-86` |
| DM-19 | L | Пример записи использует невалидные значения UUID (`a-valid-uuid`, `floor-uuid`) и не демонстрирует обязательные поля/типизацию. | `data_model.md:88-107` |
| DM-20 | M | `Route` описан как путь, назначенный «цепи или набору цепей», но Circuit не имеет ссылки на Route, API `assign_route` не формализует сторону владения и кардинальность. | `data_model.md:44`; `api_contracts.md:41`; ER |

## 4. Предлагаемая уточнённая карта связей (для решения архитектора)

| Связь | Предлагаемая кардинальность | Примечание |
|---|---|---|
| Project → Building/Floor/Zone/Space/Circuit/Route/Panel/Device | 1—N, все сущности project-scoped | Все ссылки только внутри проекта |
| Floor → Zone, Floor → Space | 1—N | Zone не может ссылаться на Space другого Floor |
| Space → Zone | N—1 (с флагом primary) или N—N | Требует решения; совместимо с текущим «один основной Zone» |
| Space → Device/Instance | 1—N | Device обязательно имеет Space (или явное исключение) |
| ComponentDefinition → ComponentInstance | 1—N | Definition версионируется; Instance имеет UUID и snapshot |
| Device/Instance → Terminal | 1—N | Терминалы создаются по шаблону Definition |
| Circuit → Terminal/DeviceMembership | 1—N | Явная связь; устройство может быть на нескольких цепях только через разные терминалы |
| Circuit → Breaker | N—1 (или N—N при многополюсном аппарате) | Breaker принадлежит Panel; все цепи одного Breaker в том же Panel |
| Panel → Breaker | 1—N | Panel имеет пространственную привязку |
| Route → Segment | 1—N | Segment принадлежит ровно одному Route |
| Segment → Node (start/end) | N—1 дважды | Node может быть общим для нескольких Route/Segment; координаты согласованы |
| Route ↔ Circuit | N—N или Route принадлежит Circuit | Требует решения; API assign_route |
| CableRun → Circuit | N—1 или N—N | Требует решения; для v1.0 рекомендуется N—1 |
| CableRun ↔ Segment | N—N с порядком/долей | Хранить упорядоченный список участков и длину; сегмент может нести несколько кабелей |
| CableRun → ConduitRun | N—1 (на участке допускается N—N) | Для v1.0 минимум: один CableRun целиком в одном ConduitRun; переходы — отдельным решением |
| ConduitRun ↔ Segment/Route | N—N/1—N | Обязательно для длины и заполнения; отсутствует сейчас |
| Terminal → ElectricalConnection | 1—N при 2 ролях на connection | Каждая связь ровно между двумя разными терминалами |
| Terminal → ControlConnection | 1—N с ролями source/target | Не порождает ElectricalConnection автоматически |
| ElectricalConnection → Circuit | N—1/N—N | Требует решения; нужно для валидации цепи |
| CatalogItem → ComponentDefinition | 1—N (версии) | Требует решения; сейчас не определено |

## 5. Каталог инвариантов

Статус: **E** — явно есть в документах; **I** — неявно следует; **M** — отсутствует, требуется сформулировать; **C** — противоречие.

| ID | Инвариант | Статус | Источник/пробел |
|---|---|---|---|
| INV-01 | Каждая логическая сущность имеет уникальный UUID; `persistent_id` не является бизнес-идентификатором. | E | `data_model.md:5-7`; `AGENTS.md:50-51` |
| INV-02 | UUID уникален в области проекта; ссылки не пересекают границы проекта. | M | не зафиксировано |
| INV-03 | Удаление помечает запись tombstone; ссылки на удалённые записи не участвуют в активных связях. | I/M | `data_model.md:10`; правила каскада отсутствуют |
| INV-04 | Каждый Building принадлежит Project; Floor — Building; Space — Floor; Zone — Floor. | I/M | ADR-018; нет полей/валидации в contracts |
| INV-05 | Space может входить только в Zone своего Floor; для v1.0 — не более одного основного Zone. | C | `data_model.md:75` vs ER `ZONE o|--o{ SPACE` |
| INV-06 | Device ссылается на существующий Space; `floor_uuid` согласован с Floor этого Space. | M | `data_model.md:32,76` |
| INV-07 | Device не может ссылаться на CatalogDefinition, которого нет; snapshot фиксируется при размещении. | E/I | `data_model.md:9,117-121`; ADR-012/017 |
| INV-08 | ComponentInstance имеет собственный UUID независимо от Definition; Definition не удаляется, пока есть зависимые Instance. | E/I | ADR-017; не формализовано удаление |
| INV-09 | Terminal принадлежит ровно одному ComponentInstance; обозначение терминала уникально в пределах экземпляра. | M | ADR-016; нет полей |
| INV-10 | ElectricalConnection/ControlConnection ссылаются ровно на два существующих различных терминала. | M | ER не выражает; ADR-016 |
| INV-11 | ControlConnection не создаёт ElectricalConnection автоматически без явного правила. | E | `api_contracts.md:81`; ADR-016 |
| INV-12 | Терминалы, соединяемые ElectricalConnection, должны быть совместимы по напряжению/полярности/типу и принадлежать допустимой цепи. | M | нет правил совместимости/DRC |
| INV-13 | Segment принадлежит ровно одному Route; start_node ≠ end_node; оба Node существуют в проекте. | I/M | `data_model.md:45-46`; ER не фиксирует |
| INV-14 | Геометрия Segment непрерывна: начальная/конечная точки совпадают с координатами start/end Node в допуске; длина вычисляется из геометрии. | M/E | `data_model.md:114`; `geometry_spec.md` |
| INV-15 | Граф Route не содержит разрывов/висячих сегментов (кроме разрешённых конечных точек) и соответствует правилам DRC. | M | ADR-005; DRC не специфицирован |
| INV-16 | CableRun относится к существующей Circuit (или цепям по решению) и проходит по непрерывной упорядоченной последовательности Segment. | I/M | `data_model.md:79-82`; порядок не описан |
| INV-17 | Длина CableRun = сумма длин пройденных Segment + явно заданные запасы; не равна длине ConduitRun. | E/I | ADR-015; `api_contracts.md:78`; формула не утверждена |
| INV-18 | ConduitRun связан с участком Route/Segment; содержащиеся CableRun проходят по этим Segment; fill ratio вычисляется. | M | отсутствует связь Conduit↔Segment |
| INV-19 | Circuit имеет валидную защиту: Breaker принадлежит тому же Panel, что и Circuit; номинал/полюсность согласованы; кабель согласован с защитой по DRC. | I/M | `data_model.md:64,86`; `api_contracts.md:43`; правила отсутствуют |
| INV-20 | Устройства/терминалы цепи совместимы по напряжению, числу фаз, частоте; сумма нагрузок не превышает защиту. | M | нет спецификации расчётов/DRC |
| INV-21 | Route/Segment/CableRun/ConduitRun изменения инвалидируют только зависимые расчёты и документы. | E | `api_contracts.md:70`; нет dependency graph контракта |
| INV-22 | Геометрическая ссылка (`persistent_id`, `instance_path`, `model_guid`) валидируется при загрузке по UUID, типу, роли и принадлежности модели; потеря ссылки → rebuild. | E | `geometry_spec.md:21-38` |
| INV-23 | Любое изменение проекта выполняется в одной SketchUp operation; Undo/Redo согласованно откатывает доменные записи и геометрию. | E | ADR-011; `api_contracts.md:55-66` |
| INV-24 | `data_revision` монотонно растёт при успешной команде; повторный `request_id` не меняет состояние. | E/I | `api_contracts.md:72-74`; `storage_spec.md:58-74` |
| INV-25 | JSON snapshot не перезаписывает более новую ревизию SKP; hash вычисляется канонически; запись atomic. | E | `storage_spec.md:42,58-83` |
| INV-26 | Расчётные/производные поля (длины, площади, load summary) не являются независимым источником истины и пересчитываются/инвалидируются. | C/E | `data_model.md:7-8,22,41,114` |
| INV-27 | Все сущности и связи имеют корректную область проекта и не ссылаются на несуществующие UUID; удаление выполняется с учётом tombstone. | M | referential integrity не описана |

## 6. Пробелы в форматах хранения и сериализации

- Нет JSON Schema для `project.json`, `manifest.json`, отдельных записей и split-файлов (`storage_spec.md:31-56`).
- Не зафиксированы правила канонического JSON: порядок ключей, нормализация чисел (float precision), Unicode normalization, исключаемые поля, сортировка массивов для `content_hash` (`storage_spec.md:42`).
- Не описано, какие записи хранятся в `Model` AttributeDictionary, а какие — на `Group`/`ComponentInstance`; это влияет на потерю данных при удалении геометрии пользователем.
- Нет описания формата `record_counts`, индексов поиска UUID→entity/persistent_id, chunk naming.
- Не определены версия UUID (v4), регистр, сериализация `null`, даты (UTC ISO-8601).
- Нет правил для строк/времени в SKP: `saved_at` и часовой пояс, влияние времени на hash.
- Нет схемы tombstones и правил компактизации.

## 7. Необходимые решения по данным (до frozen baseline)

1. Утвердить отношение `Device` ↔ `ComponentInstance` и роль `CatalogItem`/`CatalogDefinition` (подтип, алиас или отдельная связь).
2. Добавить полные таблицы атрибутов для всех сущностей и типы/enum/value objects.
3. Закрыть связи: ConduitRun↔Segment/Route, Circuit↔Terminal/Device, Route↔Circuit, CableRun↔Segment (ordered), ElectricalConnection↔Circuit/CableRun, Panel↔Space.
4. Зафиксировать кардинальности Zone↔Space, CableRun↔ConduitRun, Breaker↔Circuit, Line membership.
5. Утвердить каталог инвариантов INV-01…INV-27 и место их проверки (domain/DRC/repository).
6. Утвердить единую модель ревизий, tombstone, canonical JSON и schema versioning.
7. Ввести `StandardsProfile`, `CableSpec`/`ConduitSpec`, `CatalogSnapshot` в data_model и storage mapping.
