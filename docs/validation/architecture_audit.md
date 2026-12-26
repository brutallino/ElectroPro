# Architecture Audit — Phase 0.5

## 1. Область и метод

Проведён статический аудит документации Phase 0 без изменения исходных документов и без запуска SketchUp.

Проверенные документы:
- `AGENTS.md`, `README.md`
- `architecture.md`, `data_model.md`, `storage_spec.md`, `api_contracts.md`
- `bridge_spec.md`, `geometry_spec.md`, `localization.md`, `testing.md`, `roadmap.md`
- `uml/entity_relationships.md`, `uml/component_diagram.md`, `uml/bridge_sequence.md`
- все ADR: `adr/ADR-001` … `adr/ADR-018`

Ограничение: выводы о поведении SketchUp API в этом отчёте не являются проверенными фактами. Они вынесены в `sketchup_api_risks.md` и `prototype_plan.md`.

Обозначения серьёзности:
- **Critical** — блокирует корректную реализацию или делает контракт неоднозначным.
- **High** — существенный пробел/противоречие, требует решения до соответствующей фазы.
- **Medium** — влияет на качество, тестируемость или эксплуатацию.
- **Low** — редакционная/уточняющая несогласованность.

## 2. Итоговая оценка

Документация задаёт хороший каркас (слои, ADR-015–018, разделение SKP/JSON, требования к транзакциям и валидации), но **не готова к freeze Phase 0**:

- 10 из 14 базовых ADR имеют статус `Proposed`, при этом exit criteria и roadmap требуют «Approve ADRs».
- Roadmap содержит условные формулировки `(if approved)` для ADR-015/016, уже принятых как обязательные.
- Каталог сервисов не покрывает полный жизненный цикл `CableRun`/`ConduitRun`, `Documentation`, `Standards`.
- Границы транзакций не учитывают побочные эффекты вне SketchUp (JSON-файлы, журнал идемпотентности).
- Контракты не содержат DTO-схем, реестра ошибок, схем событий и правил конкурентности.
- Критерии выхода из Phase 0 частично неизмеримы.

Количество находок: **20** (Critical — 2, High — 9, Medium — 8, Low — 1).

## 3. Реестр находок

| ID | Severity | Находка | Доказательства | Влияние | Требуемое действие |
|---|---|---|---|---|---|
| ARCH-01 | Critical | Не определены статусы ADR-001…014; только ADR-015…018 явно приняты пользователем. При этом `roadmap.md:72` требует «Approve ADRs», а `roadmap.md:22` — «подтверждены … прототипы». | `adr/ADR-001`…`ADR-014` — `Status: Proposed`; `adr/ADR-003/006/007/010` — `Accepted as user requirement`; `README.md:11-14`; `roadmap.md:16-23,68-75` | Неясно, какие решения обязательны для реализации и что считается базовой линией Phase 0 | Архитектор должен утвердить/отклонить каждый ADR-001…014 и зафиксировать правило изменения статусов |
| ARCH-02 | High | Roadmap противоречит принятым ADR-015 и ADR-016. | `roadmap.md:40` — `cable and conduit runs (if approved)`; `roadmap.md:47` — `terminal-level connections (if approved)`; `README.md:12`; `agreement ADR-015/016` | Принятые обязательные сущности выглядят опциональными, возможно их исключение из Phase 2/3 | Исправить roadmap после согласования (в рамках отдельного изменения документации) |
| ARCH-03 | High | Несоответствие между модулями архитектуры и сервисами API. Нет `DocumentationService`, `StandardsService`, `ValidationService` (есть `DRCService`), `SpatialService` не отражён в списке модулей как отдельный сервис, `CatalogService` не соответствует `Catalogs`. | `architecture.md:23-31,72-87`; `api_contracts.md:33-49`; `testing.md:38` | Непонятно, через какой публичный контракт выполняются отчёты, стандарты, миграции справочников | Составить матрицу «модуль → сервис → команды/запросы → события → ошибки» |
| ARCH-04 | Critical | Отсутствует контракт жизненного цикла `CableRun` и `ConduitRun`. В API есть только `RoutingService.associate_cable_run`; нет создания, изменения, удаления `CableRun`/`ConduitRun`, назначения conduit на сегменты, включения cable в conduit. | `data_model.md:48-52`; `api_contracts.md:39,78-80`; `architecture.md:78-79` | Реализация ADR-015 невозможна по контракту; расчёт длины кабеля/гофры нечем оркестрировать | Определить операции, владельца агрегата и DTO для CableRun/ConduitRun |
| ARCH-05 | High | `CircuitService.assign_route`/`assign_cable_run` пересекается с `RoutingService.associate_cable_run`; команда `assign_device` не имеет опоры в модели (связь Circuit↔Device/Terminal не определена). | `api_contracts.md:39-42`; `architecture.md:92`; `data_model.md:40-64,78-86`; `uml/entity_relationships.md:12-21` | Дублирование владения связями и невозможность реализовать назначение устройств на цепь без доменных изменений | Решить, какой сервис владеет каждой связью; ввести явную доменную связь Circuit↔Terminal/Device |
| ARCH-06 | High | Transaction boundary описан только для SketchUp operation, но не для внешних побочных эффектов: записи JSON, backup, журнал `request_id`, логи. | `api_contracts.md:55-66`; `bridge_spec.md:38-45`; `storage_spec.md:76-83`; `architecture.md:95` | При откате/Undo SketchUp внешние файлы останутся изменёнными → рассинхронизация SKP и JSON | Зафиксировать правило: внешние записи только вне транзакции или через компенсирующие действия; описать жизненный цикл snapshot |
| ARCH-07 | High | Идемпотентность описана лозунгом: нет области действия, TTL, формата журнала, поведения для query, replay-ответа, взаимодействия с Undo и перезапуском. | `api_contracts.md:72-74`; `bridge_spec.md:42-45` | Повторная доставка может создать дубликаты либо вернуть неверный ответ; неясно, где хранить журнал | Специфицировать idempotency key, scope, retention, replay и поведение при Undo |
| ARCH-08 | High | Несогласованные форматы ответа API и bridge: в `api_contracts.md` `request_id` внутри `meta`, в `bridge_spec.md` — на верхнем уровне; `meta.revision` есть только в bridge; нет версии протокола и примера ошибки bridge. | `api_contracts.md:7-28`; `bridge_spec.md:14-36` | Разные парсеры на JS/Ruby, ошибки валидации не имеют контракта, эволюция протокола не управляема | Утвердить единый DTO, `protocol_version`, `request_id`, `meta`, error-envelope |
| ARCH-09 | Medium | Утверждение «обрабатывать несколько одновременных запросов» не согласовано с однопоточной моделью Ruby в SketchUp; не описаны очередь, порядок, блокировка, отмена долгих операций. | `bridge_spec.md:42-45`; `architecture.md:95` | Гонки/переупорядочивание команд, зависание UI, невозможность timeout на Ruby-стороне | Зафиксировать последовательную очередь команд и семантику progress/timeout |
| ARCH-10 | Medium | Модель ошибок неполна: нет реестра кодов, допустимых severity, семантики warnings, обязательности `entity_uuid`, правил для validation-ошибок bridge. | `architecture.md:97-101`; `api_contracts.md:20-29`; `bridge_spec.md:61-67` | UI не может надёжно локализовать и обработать ошибки; контракт невозможно тестировать | Ввести реестр кодов/ключей и JSON Schema ошибок |
| ARCH-11 | Medium | Component diagram не отражает все заявленные модули (Geometry, Validation/DRC, Calculations, Localization, Import/Export), не показывает источник каталога и направление внедрения репозиториев. | `uml/component_diagram.md:3-23`; `architecture.md:13-47,70-87` | Диаграмма не является полным отражением архитектурных границ | Обновить диаграмму и добавить правило проверки зависимостей |
| ARCH-12 | Medium | Bridge sequence не показывает ветку ошибки/валидации/abort, обновление ревизии и idempotency cache; запись geometry приписана Repo, что противоречит выделенному Geometry adapter/GeometryService. | `uml/bridge_sequence.md:12-23`; `architecture.md:40-46,62-68`; `api_contracts.md:55-66`; `geometry_spec.md:17-24` | Диаграмма вводит в заблуждение относительно ответственности за геометрию и откат | Дополнить sequence error/abort и разделить repository/geometry adapter |
| ARCH-13 | High | Не описан триггер синхронизации SKP↔JSON и эксплуатационные сценарии: unsaved model, Save As, открытие SKP с пустыми данными при наличии `.electropro`, перезапись/устаревание snapshot. | `storage_spec.md:3-10,44-83`; `architecture.md:105-110`; `geometry_spec.md:5` | Риск молчаливой потери данных или импорта неверной ревизии | Описать state machine сохранения/восстановления и правила выбора источника |
| ARCH-14 | Medium | NFR «большие проекты без монолитного JSON blob» не имеет численных бюджетов; JSON layout одновременно допускает `project.json` и разбиение, но критерий выбора не задан. | `architecture.md:109`; `storage_spec.md:27,44-56`; `testing.md:49-51` | Нельзя измерить производительность и принять решение о chunking | Задать целевые объёмы (devices/segments/records/file size) и бюджеты времени |
| ARCH-15 | High | Стратегия тестирования не описывает, как запускать интеграционные тесты SketchUp автоматически, где хранить `.skp` фикстуры, как версионировать Ruby/CEF, какие численные пороги release gates. | `testing.md:15-59`; `adr/ADR-014` | Регрессии SketchUp API нельзя обнаружить до релиза; release gates не измеримы | Определить test harness, фикстуры, матрицу окружений и численные gates |
| ARCH-16 | Medium | Локализация: файл `uk.json` против термина UA, не заданы правила плюрализации, проверки placeholders, форматирование чисел/дат без внешних зависимостей, язык экспортируемых отчётов в API. | `localization.md:5-30`; `api_contracts.md:49`; `testing.md:39,59` | Неполные переводы/некорректные формы в RU/UA; расхождение locale-кодов в проекте | Утвердить mapping locale и правила форматирования/плюрализации |
| ARCH-17 | Medium | `standards_profile_id` используется в Project, ADR-013 требует версионируемых профилей, но сущность/сервис/контракт профиля отсутствуют. | `data_model.md:29,67`; `adr/ADR-013`; `api_contracts.md:33-49`; `architecture.md:76` | Невозможно проследить правила DRC к источнику и версии стандарта | Определить сущность StandardsProfile, реестр правил и контракт |
| ARCH-18 | Low | Не зафиксированы соглашения об именовании пространств имён/файлов и способ принудительной проверки dependency rules (Ruby не имеет встроенного enforcement). | `architecture.md:60-68`; `testing.md:3-14` | Дрейф архитектуры при росте кодовой базы | Добавить архитектурные тесты/линтер и структуру каталогов |
| ARCH-19 | High | Не определён lifecycle каталога: источник данных, формат, версионирование, поставка в расширении, обновление snapshot, связь CatalogItem ↔ ComponentDefinition; термин `ComponentDefinition` совпадает с `Sketchup::ComponentDefinition`. | `data_model.md:34-38,66-67,117-121`; `adr/ADR-017`; `adr/ADR-012`; `architecture.md:67`; `api_contracts.md:38,82` | Смешение доменных и SketchUp-определений, неясно, как обновлять каталог и переносить определения между проектами | Ввести разграничение `CatalogDefinition` / `Sketchup::ComponentDefinition`, формат каталога и версию snapshot |
| ARCH-20 | Medium | Ревизионная модель использует разные поля (`revision`, `data_revision`, `parent_revision`, `entity.revision`, `schema_version`, `storage_format_version`) без определений и правил инкремента при Undo/Redo и tombstone. | `data_model.md:29,95`; `storage_spec.md:31-42,58-74`; `api_contracts.md:15`; `bridge_spec.md:34` | Конфликт-детект и оптимистическая конкуренция могут работать неверно | Утвердить единую модель ревизий и правила её изменения |

## 4. Трассируемость архитектурных решений

| Решение | Где закреплено | Где отражено в UML/API | Пробел |
|---|---|---|---|
| ADR-001 Modular monolith | `architecture.md:11,60-68` | `uml/component_diagram.md` | Нет enforcement зависимостей |
| ADR-002 DDD | `architecture.md:11,33-39` | Component diagram | Нет явных value objects и policy |
| ADR-003/006/007 storage | `storage_spec.md`, `architecture.md:42-45` | Не отражено в sequence полностью | Нет state machine сохранения |
| ADR-004 UUID | `data_model.md:5-7,28-67` | ER без атрибутов | Типизация ID непоследовательна; нет правил tombstone |
| ADR-005 graph routing | `data_model.md:43-46`; `architecture.md:78` | ER: Route/Segment/Node | Нет полей и инвариантов графа |
| ADR-008 geometry isolation | `geometry_spec.md` | Component diagram без Geometry | Sequence приписывает geometry Repo |
| ADR-009 bridge | `bridge_spec.md` | `uml/bridge_sequence.md` | Нет версии протокола и error path |
| ADR-010 localization | `localization.md` | Нет сервисных DTO | Код `uk` vs `UA`, нет плюрализации |
| ADR-011 transactions | `api_contracts.md:55-66` | Bridge sequence | Нет внешних side effects и вложенности |
| ADR-012 snapshots | `data_model.md:9,117-121`; `architecture.md:67` | CatalogService | Нет формата snapshot и upgrade workflow |
| ADR-013 standards | `adr/ADR-013`, `data_model.md:29` | Нет сущности/сервиса | Полный пробел |
| ADR-014 testing | `testing.md` | — | Нет harness и численных gates |
| ADR-015 CableRun/ConduitRun | `data_model.md:48-52`; `api_contracts.md:78-80` | ER частично | Нет жизненного цикла и привязки Conduit к Segment |
| ADR-016 Terminal/Connections | `data_model.md:54-59`; `api_contracts.md:81` | ER частично | Нет полей, шаблонов терминалов, связи с Circuit |
| ADR-017 Definition/Instance | `data_model.md:34-38`; `api_contracts.md:82` | ER | Device vs Instance не решён, нет CatalogItem mapping |
| ADR-018 Spatial hierarchy | `data_model.md:12-24,69-75`; `api_contracts.md:83` | ER | Нет полей, противоречие Zone cardinality |

## 5. Проверка UML

- **ER (`uml/entity_relationships.md`)**
  - Примечание `Важно: ... предложениями к утверждению` устарело: ADR-015–018 уже приняты.
  - Отсутствуют `DEVICE`, `PROJECT→CIRCUIT/ROUTE/PANEL/CONDUIT_RUN` и принадлежность всех сущностей проекту.
  - `SPACE ||--o{ COMPONENT_INSTANCE` противоречит `Space 1—N Device` в `data_model.md:76`.
  - `NODE ||--o{ SEGMENT` не выражает роли `start`/`end`; не видно, что Segment имеет ровно две конечные точки.
  - `TERMINAL ||--o{ ELECTRICAL_CONNECTION` читается как один-ко-многим от терминала, но не отражает, что каждая связь имеет ровно два терминала (роли from/to) и что терминал может иметь несколько связей.
  - Нет связи `CONDUIT_RUN` с `ROUTE`/`SEGMENT`.
  - Нет связи `CIRCUIT` с `TERMINAL`/`DEVICE` и с `ROUTE`.
  - Нет `PANEL` ↔ `SPACE/DEVICE` и проверки принадлежности `BREAKER` и `CIRCUIT` одному щиту.
  - Нет `TERMINAL` → `COMPONENT_DEFINITION` (шаблоны терминалов).

- **Component diagram (`uml/component_diagram.md`)**
  - Неполный список модулей относительно `architecture.md:70-87`.
  - `CAT` не имеет связи с источником данных (файлы расширения/репозиторий); не показано, что `CatalogService` зависит от абстракции репозитория каталога.
  - Не показано, что Geometry adapter является частью Infrastructure и вызывается Application, а не Repository.

- **Bridge sequence (`uml/bridge_sequence.md`)**
  - Нет веток `validate error`, `domain invariant error`, `abort_operation`, `rescue`, возврата ошибки.
  - Нет шага обновления `data_revision`, записи idempotency cache, отправки events.
  - Шаг `Repo->>SU: update AttributeDictionary / geometry` размывает ответственность Geometry adapter.

## 6. Проверка контрактов API и bridge

| Область | Состояние | Проблема |
|---|---|---|
| Envelope | Defined | Не унифицирован между API и bridge (ARCH-08) |
| DTO действий | Отсутствуют | Нет JSON Schema/полей запроса и ответа для каждой операции |
| Разделение command/query | Заявлено | Нет пометки операций как command/query в таблице |
| Валидация | Заявлена | Нет ограничений размеров, диапазонов, обязательных полей per-action |
| Транзакции | Defined | Не учтены внешние side effects, вложенные операции, поведение исключений |
| Идемпотентность | Заявлена | Нет механики и хранения (ARCH-07) |
| События | Перечислены примеры | Нет schema, channel, версии, гарантий порядка/доставки; нет связи domain events и bridge events |
| Ошибки | Формат есть | Нет реестра кодов, severity, warnings, bridge-level ошибок |
| Прогресс/долгие операции | Упомянут | Нет API, корреляции с request_id, поведения при закрытии диалога |
| Пагинация/листинги | Отсутствует | `list/find/search` без limit/cursor/сортировки |
| Версионирование протокола | Отсутствует | Нет `protocol_version` и политики обратной совместимости |

Покрытие сервисов основными доменными сущностями:

- `SpatialService` не покрывает update/delete/move для Building/Floor/Zone, list/get иерархии.
- `DeviceService` не покрывает `move`, изменение привязки к Space, работу с терминалами и назначение на цепь.
- `RoutingService` не покрывает Segment update/delete/split, ConduitRun lifecycle, CableRun create/update/delete.
- `ConnectionService` не покрывает изменение/удаление терминала и явные операции над ElectricalConnection отдельно от ControlConnection (кроме общего `connect_terminals`).
- `PanelService` не покрывает удаление/изменение breaker, перенос панели, проверку совместимости breaker/circuit.
- `CalculationService` не имеет контракта инвалидации/кэша и структуры результата.
- `DRCService` не имеет структуры violation и привязки к standards profile.
- `GeometryService` не должен быть доступен Presentation напрямую, но в таблице публичных операций не помечен как internal.
- `StorageService` смешивает SKP load и JSON restore без разделения семантики.
- Нет `DocumentationService`/report generation и `StandardsService`.
- `ImportExportService.export_xlsx` вводит зависимость, не согласованную с правилом «не вводить лишние зависимости» (`AGENTS.md:58`).

## 7. Приоритеты до freeze Phase 0

1. Утвердить статусы ADR-001…014 и устранить противоречия roadmap с ADR-015/016 (ARCH-01, ARCH-02).
2. Определить жизненный цикл CableRun/ConduitRun и владельцев связей Circuit/Route/CableRun (ARCH-04, ARCH-05, ARCH-17).
3. Зафиксировать единый контракт ответа/ошибок/событий/идемпотентности (ARCH-06…10).
4. Синхронизировать ER/данные/API с ADR-015–018 (см. `data_model_audit.md`).
5. Утвердить прототипы и измеримые критерии до начала Phase 1 (`prototype_plan.md`).
