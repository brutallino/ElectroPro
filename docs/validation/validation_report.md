# Validation Report — Phase 0.5 Technical Validation

## 1. Резюме

Проведён полный статический аудит документации Phase 0 (README, architecture, data_model, storage, API contracts, bridge, geometry, localization, testing, roadmap, UML и ADR-001…ADR-018). Исходные документы не изменялись; созданы только отчёты в `docs/validation/`.

**Вердикт:** документация содержит рабочую архитектурную основу, но **не готова к freeze Phase 0 и переходу в Phase 1** без решений архитектора. Основные блокеры — неопределённый статус 10 ADR, непокрытые контракты CableRun/ConduitRun и Circuit↔Device/Terminal, отсутствие формальных спецификаций сущностей и инвариантов, а также непроверенные риски SketchUp API.

- Находок по архитектуре: 20 (Critical 2, High 9, Medium 8, Low 1).
- Находок по данным/ER: 20 (Critical 3, High 9, Medium 7, Low 1).
- Технических рисков API: 20 (RISK-01…RISK-20), все со статусом **Unverified**.
- Предложено прототипов: 12 (P-01…P-12), включая P-11 как decision spike по XLSX.

**Живые тесты не проводились**: в среде выполнения отсутствует SketchUp Pro 2024+, поэтому ни один API-риск не подтверждён и не опровергнут. Все утверждения о поведении API помечены как требующие прототипа.

## 2. Что было inspected

| Документ | Результат проверки |
|---|---|
| `AGENTS.md` | Роли, ограничения, обязательные документы, запрет менять архитектуру и ADR без согласования |
| `README.md` | Статус решений: ADR-015…018 приняты; остальные ADR не перечислены как принятые |
| `architecture.md` | Слои и модули; несоответствие модулей сервисам; нет Standards/Documentation |
| `data_model.md` | Есть ключевые сущности, но нет атрибутов большинства из них и формальных инвариантов |
| `storage_spec.md` | Описаны принципы, но нет JSON Schema, canonical JSON, state machine сохранения и chunking-алгоритма |
| `api_contracts.md` | Есть envelope и список сервисов; нет DTO, реестра ошибок, событий, идемпотентности, lifecycle CableRun/ConduitRun |
| `bridge_spec.md` | Есть правила, но протокол не версионирован, envelope расходится с API, concurrency не формализована |
| `geometry_spec.md` | Есть стратегия изоляции и ссылок; нет типизации transform/instance_path и правил reconciliation |
| `localization.md` | Есть RU/UA/EN, но код `uk` vs UA, плюрализация и форматирование не специфицированы |
| `testing.md` | Стратегия заявлена, но нет harness, фикстур, матрицы запуска и численных gates |
| `roadmap.md` | Exit criteria противоречат статусам ADR и принятым ADR-015/016 |
| `uml/*` | ER устарел и неполон; component diagram неполный; bridge sequence без ошибок/abort |
| `adr/ADR-001…018` | ADR-015…018 приняты; ADR-001…014 в основном Proposed |

## 3. Что было изменено

Изменены только добавленные файлы результатов Phase 0.5:

- `docs/validation/architecture_audit.md`
- `docs/validation/data_model_audit.md`
- `docs/validation/sketchup_api_risks.md`
- `docs/validation/prototype_plan.md`
- `docs/validation/validation_report.md`

Исходные документы Phase 0, ADR и UML **не изменялись**.

## 4. Что было протестировано

- Статическая проверка согласованности сущностей между `data_model.md`, `uml/entity_relationships.md`, `storage_spec.md`, `api_contracts.md`, `geometry_spec.md` и ADR-012/015/016/017/018.
- Проверка покрытия модулей архитектуры сервисами API и операциями.
- Проверка ссылочной целостности понятий: UUID/ID, revision, schema_version, snapshot, tombstone, transaction boundary.
- Проверка соответствия bridge/API envelope и sequence-диаграммы.
- Формирование реестра API-рисков и плана прототипов с измеримыми критериями.

Не выполнялось:
- запуск SketchUp, Ruby-скриптов прототипов, HtmlDialog;
- измерение производительности AttributeDictionary/JSON/геометрии;
- проверка API 2024 на Windows/macOS.

## 5. Что прошло

- Определён состав документации Phase 0 и охват аудита.
- Подтверждено наличие всех четырёх обязательных решений ADR-015…018 в `data_model.md` и `api_contracts.md` (на концептуальном уровне).
- Подтверждено, что SKP как основной источник и JSON как переносимый snapshot зафиксированы в README, ADR-003/006/007 и storage_spec.
- Подтверждено, что transaction boundary, UUID-идентичность и geometry isolation заявлены как архитектурные принципы.
- Все выявленные противоречия и пробелы классифицированы и привязаны к документам/строкам.
- Составлен план прототипов P-01…P-12 с измеримыми критериями и матрицей «риск → прототип».

## 6. Что не прошло (выявленные несоответствия)

### Блокеры (Critical)

1. **ARCH-01** — статусы ADR-001…014 не утверждены, при этом exit criteria требуют approve ADRs.
2. **ARCH-04** — нет контракта жизненного цикла `CableRun`/`ConduitRun`; ADR-015 не реализуем по API.
3. **DM-01/DM-02/DM-03** — не определены `Device` vs `ComponentInstance`, атрибуты ключевых сущностей, связь ConduitRun с Route/Segment.

### Критические противоречия данных

- **DM-04** — нет связи Circuit ↔ Device/Terminal при наличии `assign_device`.
- **DM-05** — Terminal/Connections не имеют полей и семантики multi-way switching.
- **DM-06** — дублирование источников истины: `cable_spec_id`, `protection_ref`, `panel_uuid` vs CableRun/Breaker/Panel.
- **DM-07** — противоречие кардинальности Zone↔Space и избыточность `floor_uuid` + `space_uuid`.
- **ARCH-02** — roadmap называет принятые ADR-015/016 опциональными.

### Архитектурные и эксплуатационные пробелы

- **ARCH-05…ARCH-10** — несогласованные контракты, идемпотентность, transaction side effects, envelope, concurrency, ошибки.
- **ARCH-11…ARCH-12** — неполные/противоречивые UML-диаграммы.
- **ARCH-13** — нет state machine синхронизации SKP↔JSON и правил Save As/unsaved model.
- **ARCH-15/16/17/19** — отсутствуют test harness, полная локализация, StandardsProfile и lifecycle каталога.
- **DM-08…DM-20** — общий конверт, типизация ID, revision, инварианты, geometry_ref, derived-поля, tombstones, кардинальности и неформализованные связи.

## 7. Что осталось непроверенным

Все технические риски `sketchup_api_risks.md` (RISK-01…RISK-20) остаются **Unverified**:

- лимиты и производительность AttributeDictionary;
- атомарность и Undo/Redo для атрибутов и геометрии;
- сохранение `persistent_id`/`instance_path` после reopen/Save As/copy/paste;
- точность конвертации единиц и размещения геометрии;
- поведение observers при пользовательских правках;
- ограничения HtmlDialog bridge по payload/асинхронности/закрытию;
- атомарность записи `.electropro` на Windows/macOS;
- производительность JSON/геометрии на больших проектах;
- версии Ruby/CEF и доступность зависимостей (включая XLSX).

## 8. Готовность Phase 0.5

Для перехода к Phase 1 необходимо:
1. Получить ответы архитектора на вопросы раздела 9.
2. Выполнить прототипы P-01…P-10 и P-12 (минимум критические: P-01, P-02, P-03, P-04, P-05, P-06, P-08, P-09); P-11 — для решения по XLSX.
3. Зафиксировать результаты прототипов и утвердить fallback-решения.
4. После утверждения — внести согласованные правки в исходные документы отдельной задачей (не в рамках этого аудита).
5. Утвердить численные performance/release бюджеты и test harness.

## 9. Вопросы, требующие решения архитектора

Формат: **ID — вопрос** (приоритет; варианты / рекомендация).

1. **Q-01** — Каков окончательный статус ADR-001…ADR-014? (Critical; принять/отклонить каждый; рекомендуется зафиксировать все как Accepted либо явно перенести в отдельный backlog с правилом, что они не блокируют Phase 1).
2. **Q-02** — Подтверждаете ли вы, что ADR-015/016 обязательны уже в Phase 2/3, и нужно ли исправить формулировки roadmap «(if approved)»? (Critical; рекомендуется да — исправить).
3. **Q-03** — Как соотносятся `Device`, `ComponentInstance` и `CatalogDefinition`? Является ли Device подтипом Instance, отдельной сущностью или алиасом? Как `CatalogItem` связан с `ComponentDefinition`? (Critical; рекомендуется: `Device` — доменный подтип/роль `ComponentInstance`, Definition — версионируемый каталоговый шаблон с отдельным ID).
4. **Q-04** — Какова кардинальность Zone↔Space и обязательность Space для Device? Может ли Space входить в несколько Zone; нужен ли флаг основной зоны; обязателен ли `floor_uuid` у Device? (High; рекомендуется: Space входит в 0..1 основной Zone, Zone и Space на одном Floor, Device обязательно привязан к Space, `floor_uuid` производный).
5. **Q-05** — Как `ConduitRun` связан с Route/Segment и как `CableRun` входит в `ConduitRun`? Допускаются ли переходы кабеля между conduit по пути? (Critical; рекомендуется для v1.0: ConduitRun привязан к упорядоченной последовательности Segment, CableRun либо целиком в одном ConduitRun, либо явные transition points — решить до ER).
6. **Q-06** — Какова кардинальность Route↔Circuit и CableRun↔Circuit? Может ли CableRun обслуживать несколько цепей? (High; рекомендуется для v1.0: CableRun принадлежит одной цепи; Route может обслуживать одну или несколько цепей — зафиксировать явно).
7. **Q-07** — Как реализуется `CircuitService.assign_device`: через Terminal, через явную связь Device↔Circuit или через membership-сущность? Может ли устройство быть на нескольких цепях через разные терминалы? (Critical; рекомендуется явная сущность/связь CircuitMembership на уровне Terminal).
8. **Q-08** — Какова кардинальность Breaker↔Circuit и правило согласованности с Panel? Нужны ли одновременно `Circuit.cable_spec_id`/`protection_ref` и отдельные CableRun/Breaker? (High; рекомендуется: Breaker N—1 Circuit (или N—N только для многополюсных с явной моделью), Breaker и Circuit в одном Panel; убрать дубли из Circuit, оставив ссылки на явные сущности).
9. **Q-09** — Какие атрибуты и семантику имеют Terminal, ElectricalConnection, ControlConnection; как выражаются многопостовые/проходные/перекрёстные схемы и связь связей с цепью/кабелем? (High; рекомендуется утвердить поля, роли source/target/from/to, terminal function и шаблоны терминалов в Definition).
10. **Q-10** — Каков единый формат общего конверта сущностей и типизация идентификаторов? Все ID — UUID v4 или строковые ID каталога допустимы? (High; рекомендуется: все проектные сущности — UUID v4; каталоговые/стандартные ID — versioned string с отдельным namespace; общий конверт для всех записей).
11. **Q-11** — Какова единая модель ревизий (`revision` vs `data_revision`/`parent_revision`, entity revision) и как она меняется при Undo/Redo? (High; рекомендуется монотонный `data_revision` только на Project + отдельный счётчик изменения сущности, фиксировать поведение при Undo явным правилом).
12. **Q-12** — Каковы правила tombstones: каскадное удаление, восстановление, компактизация, участие в hash/индексах? (Medium; рекомендуется явный tombstone с причиной/временем и правилами referential integrity).
13. **Q-13** — Каковы canonical JSON правила, схема версионирования, порог перехода к split-файлам и формат chunking? (High; рекомендуется спецификация canonical JSON + порог по размеру/числу записей после P-05/P-10).
14. **Q-14** — Когда и как SKP синхронизируется с JSON: unsaved model, Save As, отсутствие плагина при открытии, auto-import из `.electropro`? (Critical; рекомендуется SKP всегда первичен; `.electropro` только явный export/restore, автоприменение запрещено; state machine описать до Phase 1).
15. **Q-15** — Подтверждаете ли запрет внешних файловых записей внутри SketchUp operation и что JSON/backup/journal пишутся только вне неё (или через компенсацию)? (Critical; рекомендуется да — зафиксировать как обязательное правило).
16. **Q-16** — Какой единый формат API/bridge envelope, версия протокола, реестр кодов/severity/warnings, схемы событий и формат progress? (High; рекомендуется один DTO с `protocol_version`, `request_id` на верхнем уровне, error registry и JSON Schema).
17. **Q-17** — Какая механика идемпотентности (scope, TTL, хранение, replay, query vs command, Undo) и какова модель очереди/конкурентности/таймаута для bridge? (High; рекомендуется последовательная очередь команд на Ruby-стороне, journal в SKP-атрибутах или памяти с явным TTL, JS timeout только уведомляет UI).
18. **Q-18** — Кто владеет операциями создания/обновления/удаления CableRun/ConduitRun и связями Circuit↔Route/CableRun; нужны ли сервисы Documentation/Standards/Validation? (Critical; рекомендуется единый RoutingService для физических прогонов, CircuitService для назначений, отдельные Documentation/Standards contracts).
19. **Q-19** — Какова сущность StandardsProfile, формат правил DRC и структура violation? (Medium; рекомендуется versioned JSON/YAML-профиль с provenance и DRCResult с code/severity/entity/rule_id).
20. **Q-20** — Как распространяется и версионируется каталог, кто владеет `Sketchup::ComponentDefinition`, как выполняется явное обновление snapshot? (High; рекомендуется встроенный read-only каталог + project snapshot; `CatalogDefinition` отдельно от SketchUp Definition).
21. **Q-21** — Какие locale-коды использовать (`uk` vs `UA`), правила плюрализации, форматирования чисел/дат и выбора языка отчётов? (Medium; рекомендуется BCP-47 `ru`, `uk`, `en`; UA отображать как алиас `uk`).
22. **Q-22** — Какой test harness/CI для SketchUp интеграционных тестов, где хранить `.skp` фикстуры, какие версии в матрице и какие численные release gates? (High; рекомендуется минимум Windows/macOS × SketchUp 2024 + актуальная; ручной/полуавтоматический прогон до появления автоматизации).
23. **Q-23** — Оставлять ли XLSX в объёме v1.0 и допустима ли новая зависимость для его генерации? (Medium; рекомендуется CSV в ранних фазах, решение по XLSX после P-11).
24. **Q-24** — Как маркировать `ElectroPro_Root` (не только по имени), каков точный формат `transform`/`instance_path` и какова политика reconciliation при ручных правках? (High; рекомендуется UUID-маркер в AttributeDictionary + observers как ускоритель + reconciliation при открытии; ручные правки не перезаписывать автоматически).
25. **Q-25** — Нужно ли фиксировать `saved_at` через наблюдатель сохранения SketchUp или только через явные операции и ревизию? (Medium; зависит от P-04/P-05; рекомендуется не полагаться на время, использовать ревизию/hash как основной признак актуальности).

## 10. Рекомендуемый следующий шаг

1. Архитектор отвечает на Q-01…Q-25 (в первую очередь Critical/High).
2. Запускаются прототипы в порядке `prototype_plan.md` §4 (P-01 → P-03/P-02 → P-04/P-05 → P-06/P-07 → P-08 → P-09 → P-12 → P-10; P-11 параллельно).
3. По результатам прототипов фиксируются фактические лимиты и fallback-решения.
4. Отдельной задачей после согласования обновляются исходные документы Phase 0, после чего baseline можно считать замороженным.
