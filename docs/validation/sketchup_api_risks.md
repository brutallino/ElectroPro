# SketchUp Ruby API Risks — Phase 0.5

## 1. Назначение и ограничения

Документ выявляет технические риски реализации ElectroPro на SketchUp Pro 2024+ (Windows/macOS, Ruby, `UI::HtmlDialog`). Проверка выполнялась **статически, без запуска SketchUp**. Ни один пункт ниже не считается проверенным фактом: статус всех рисков — **Unverified**, пока не выполнен соответствующий прототип из `prototype_plan.md`.

Требования к проверке:
- проверять на минимальной заявленной версии SketchUp 2024 и актуальной поддерживаемой, на Windows и macOS;
- фиксировать точную версию SketchUp, встроенного Ruby, версию CEF/HtmlDialog;
- для каждого API использовать feature detection/fallback, если API появился позже 2024;
- измерения выполнять на воспроизводимом синтетическом наборе данных.

## 2. Реестр рисков

| ID | Область | Риск | Severity | Вероятность | Влияние на спецификации | Прототип |
|---|---|---|---|---|---|---|
| RISK-01 | AttributeDictionary | Ограничения на размер/тип/количество атрибутов и производительность при десятках тысяч записей; большой JSON-string может превышать практические лимиты или резко замедлять save/open. | High | Medium | `storage_spec.md:12-27,88-93` | P-02, P-11 |
| RISK-02 | AttributeDictionary | Поведение `attribute_dictionary` при Unicode, вложенных массивах, `nil`, спецсимволах, очень длинных ключах/значениях; потеря точности Float. | High | Medium | `storage_spec.md:31-42`, `data_model.md:88-107` | P-02 |
| RISK-03 | Transactions | Вложенные/повторные `start_operation` из сервисов, исключения внутри operation, корректность `abort_operation`; атрибуты и геометрия должны откатываться вместе. | Critical | Medium | `api_contracts.md:55-66`; ADR-011 | P-03 |
| RISK-04 | Undo/Redo | Undo/Redo восстанавливает ли `AttributeDictionary` и `persistent_id` так же, как геометрию; не возникает ли рассогласования доменных записей и геометрии; влияние `disable_ui`/transparent flags. | Critical | Medium | `geometry_spec.md:62-64`; `testing.md:21,37` | P-03 |
| RISK-05 | Identity | Сохранение `persistent_id` после save/reopen, Save As, copy/paste, clone группы, Undo/Redo; наличие быстрого способа поиска entity по persistent_id; `entityID` нестабилен между сессиями. | Critical | High | `geometry_spec.md:17-38`; `storage_spec.md:88-93` | P-04 |
| RISK-06 | Identity | Копирование/вставка `ElectroPro_Root` или компонентов создаёт дубликаты UUID и ломает ссылки; `model.guid`/идентификатор модели может меняться при Save As; нет стратегии обнаружения клонов. | High | High | `geometry_spec.md:26-38`; `storage_spec.md:88-93` | P-04 |
| RISK-07 | Units/Geometry | Внутренние единицы SketchUp — дюймы; конвертация мм↔дюймы, округление, `Length` vs `Float`, tolerance; ошибки накапливаются в длинах маршрутов и позициях устройств. | High | High | `architecture.md:7`; `geometry_spec.md:40-46`; `data_model.md:111-115` | P-06 |
| RISK-08 | Geometry placement | Размещение на стене/потолке/полу: получение нормали и локальной системы координат через raycast/`InputPoint`/`Face`, трансформация компонента, зеркальные/масштабированные instance, вложенные `instance_path`. | High | Medium | `geometry_spec.md:38-46`; `testing.md:18-19` | P-06, P-09 |
| RISK-09 | Geometry build | Создание маршрутной геометрии (полилинии/кривые/3D-трубы), производительность и размер файла при тысячах сегментов; корректное удаление и перестроение без затрагивания чужих объектов. | High | Medium | `geometry_spec.md:5-15,48-53`; `testing.md:20` | P-07, P-11 |
| RISK-10 | Observers/User edits | Обнаружение ручного перемещения/удаления геометрии пользователем через observers без рекурсии на собственные изменения, без утечек observer-объектов; поведение при native move/scale/erase и Undo. | High | High | `geometry_spec.md:55-60`; `architecture.md:108` | P-07 |
| RISK-11 | File I/O | Запись `.electropro/` рядом с SKP: права доступа, пути с кириллицей/пробелами, UNC/сетевые диски, macOS sandbox, unsaved model (`model.path` пуст), Save As и смена пути; atomic rename на Windows при существующем файле. | High | High | `storage_spec.md:44-83` | P-05 |
| RISK-12 | File I/O | Внешний JSON не откатывается SketchUp Undo/abort; запись snapshot внутри operation может рассинхронизироваться с моделью; сбой посреди записи/нехватка места. | High | Medium | `storage_spec.md:76-83`; `api_contracts.md:55-66` | P-05 |
| RISK-13 | JSON/Hash | Производительность и память `JSON.parse`/`JSON.generate` для больших snapshot; канонический hash (порядок ключей, Float precision, Unicode); доступность stdlib `json`/`digest` в окружении SketchUp; UTF-8. | Medium | Medium | `storage_spec.md:31-56`; `architecture.md:109` | P-05, P-11 |
| RISK-14 | HtmlDialog bridge | Ограничения длины URL/`skp:` action, кодировка JSON/Unicode, передача больших payload, асинхронность и порядок callback, `execute_script` до готовности документа, закрытие/повторное открытие диалога. | Critical | Medium | `bridge_spec.md:12-67`; ADR-009 | P-08 |
| RISK-15 | HtmlDialog concurrency | Все callbacks выполняются на главном потоке; несколько in-flight запросов, долгие операции и progress, timeout на JS, невозможность прерывания Ruby-операции, зависание UI. | High | High | `bridge_spec.md:38-45`; `api_contracts.md:53` | P-08 |
| RISK-16 | Component/Catalog | Загрузка/создание `Sketchup::ComponentDefinition` из каталога, совместное использование определений, `make_unique`, purge, рост размера SKP, потеря связи Definition↔Instance после Save As/copy; вложенные определения и трансформации. | High | Medium | `data_model.md:34-38,66-67,117-121`; ADR-017 | P-09 |
| RISK-17 | Observers/Save | Отслеживание сохранения модели (Ctrl+S / Save As), актуальность `saved_at`/snapshot; доступность и надёжность AppObserver/ModelObserver для save/open/transaction; плагин может быть не загружен при открытии SKP. | Medium | Medium | `storage_spec.md:31-42`; `architecture.md:106`; ADR-006 | P-04, P-05 |
| RISK-18 | Packaging/Ruby | Версия встроенного Ruby и доступные stdlib/gems; разные версии на Windows/macOS; отсутствие XLSX в stdlib; распространение зависимостей и загрузка extension; запрет записи в папку расширения. | Medium | Medium | `api_contracts.md:45`; `architecture.md:84-87`; `AGENTS.md:58`; ADR-014 | P-01, P-12 |
| RISK-19 | Performance | Большие проекты: перебор `model.entities`, поиск по persistent_id, загрузка/сохранение, rebuild маршрутов, инвалидация расчётов; отсутствие численных бюджетов. | High | Medium | `testing.md:49-51`; `architecture.md:109`; `storage_spec.md:27` | P-11 |
| RISK-20 | Localization/UI | Кириллица RU/UA в HtmlDialog и отчетах, шрифты, locale-коды `uk` vs `UA`, форматирование чисел/дат без ICU, операции Undo с локализованными именами. | Low | Low | `localization.md:5-30` | P-13 (или в P-08) |

## 3. Детализация ключевых рисков

### 3.1 AttributeDictionary (RISK-01, RISK-02)

Проверить:
- какие Ruby-типы реально сохраняются в `AttributeDictionary` и возвращаются после reopen (String, Integer, Float, Boolean, Array, Hash, nil, вложенные структуры);
- максимальную длину строкового значения и ключа, поведение при превышении;
- производительность `set_attribute`/`get_attribute` для 10k–100k записей в одном словаре и в chunked-словарях;
- время `save` и повторного открытия SKP, размер файла, потребление памяти;
- поведение при хранении JSON-строк большого размера vs разбиение на chunks и отдельные записи;
- влияние удаления/переименования словаря на Undo/Redo;
- Unicode (RU/UA) и экранирование в ключах/значениях.

Митигация при неблагоприятном результате: chunking по сущностям/типам, отдельные словари на `Model`/группы, компактная бинарная/строковая сериализация, индексы в manifest.

### 3.2 Transaction и Undo/Redo (RISK-03, RISK-04)

Проверить:
- можно ли безопасно начинать SketchUp operation при уже активной operation; поведение `start_operation`/`commit_operation`/`abort_operation`, исключений и `rescue`;
- откатываются ли `AttributeDictionary`-изменения при `abort_operation` и Undo;
- согласованность пары «запись в AttributeDictionary + создание/изменение геометрии» после Undo/Redo;
- восстанавливаются ли `persistent_id` и ссылки на entity после Undo/Redo;
- влияние `disable_ui` и `transparent` на производительность и наблюдаемость;
- поведение при вызове команды из HtmlDialog callback, из timer, из observer;
- что происходит с `data_revision` при Undo/Redo (решение: отдельная ревизия-транзакция или монотонный счётчик?).

Митигация: единый transaction manager, запрет вложенных operations, `ensure`-блок с abort, запрет внешних file I/O внутри operation.

### 3.3 Идентичность и геометрические ссылки (RISK-05, RISK-06)

Проверить:
- `persistent_id`: уникальность в модели, сохранение после save/reopen, поведение после copy/paste, clone, Save As, Undo/Redo, purge;
- наличие и скорость поиска entity по persistent_id (если API нет — оценить стоимость собственного обхода дерева/индекса);
- `model.guid`/аналог: существует ли, меняется ли при Save As и копировании файла;
- дубликаты UUID при копировании `ElectroPro_Root`/компонентов между моделями/внутри модели;
- `Sketchup::InstancePath`/`model.active_path`, корректность хранения и восстановления пути для вложенных компонентов;
- поведение при удалении/восстановлении (Undo) групп и компонентов.

Митигация: хранить UUID в атрибутах на сущности + в model-level индексе; при загрузке валидировать соответствие UUID↔persistent_id↔instance_path; при обнаружении дублей — либо восстановление, либо явная команда «принять копию как новый объект» (без автоматического угадывания).

### 3.4 Геометрия и единицы (RISK-07, RISK-08, RISK-09)

Проверить:
- точность конвертации мм→дюймы→мм на 1000+ объектах; использование `Geom::Point3d`, `Geom::Transformation`, `Length`/`.to_f`; допуски сравнения;
- построение трансформации размещения на плоскости стены по нормали, включая ориентацию символа и offset;
- raycast/поиск поверхности (`Model#raytest` и альтернативы), производительность на сложной архитектурной модели и корректность вложенных групп;
- создание линейной геометрии маршрутов: `Entities#add_edges`, кривые/полилинии, 3D-трубы; количество сущностей, время rebuild, размер файла;
- удаление только своей геометрии по UUID/атрибутам, не затрагивая пользовательскую архитектуру;
- проверка `ElectroPro_Root`: поиск по имени ненадёжен (пользователь может переименовать/создать дубликат) — проверить хранение ссылки/маркера.

Митигация: слой Geometry adapter, явные конвертеры единиц, tolerance из настроек, rebuild из доменных данных, тесты на точность и производительность.

### 3.5 User edits / Observers (RISK-10)

Проверить:
- какие observer API доступны в 2024 (ModelObserver, EntitiesObserver, EntityObserver, AppObserver), какие события реально приходят при native move/rotate/scale/erase/undo;
- риск рекурсии при собственных изменениях и способы подавления (guard flag);
- стоимость observers на больших моделях, утечки/GC, необходимость `remove_observer`;
- привязка изменений геометрии к доменной сущности по атрибуту UUID;
- обнаружение рассинхронизации при загрузке модели без загруженного плагина.

Митигация: reconciliation-пасс при открытии, observer только как ускоритель, явные команды «принять как новую позицию» / «восстановить из домена», не автоматическое угадывание.

### 3.6 HtmlDialog bridge (RISK-14, RISK-15)

Проверить:
- фактический способ отправки сообщений JS→Ruby и Ruby→JS в 2024 (`add_action_callback`, `execute_script`, `skp:` URL и его ограничения) на Windows и macOS;
- предельный размер payload (100 KB, 1 MB, 10 MB), поведение при превышении, UTF-8/RU/UA, спецсимволы JSON;
- асинхронность: можно ли отправить несколько запросов подряд, сохраняется ли порядок, как обрабатывать ответы по `request_id`;
- поведение при закрытии диалога во время выполнения запроса и при повторном открытии;
- timeout на JS: можно ли отменить/проигнорировать зависший Ruby callback; что происходит с UI при долгой операции;
- доставка progress events через `execute_script` во время длительного Ruby-кода (нужен ли `UI.start_timer`, возможно ли обновление CEF без возврата из callback);
- ограничения CEF на используемый JS/CSS.

Митигация: компактные DTO, chunked передача больших списков, последовательная очередь команд, `request_id`, heartbeat/timeout на JS, прогресс через короткие шаги/таймеры, аккуратная очистка callback при закрытии.

### 3.7 Storage / Files (RISK-11, RISK-12, RISK-13, RISK-17)

Проверить:
- где физически хранить `.electropro/`: рядом с SKP, в пользовательской директории или только по явному экспорту; поведение при `model.path.nil?`, Save As, переносе файла;
- права записи и поведение на Windows/macOS (включая кириллицу в пути, сетевые диски, sandbox);
- атомарную запись: `Tempfile` в той же директории + `fsync`/close + `File.rename`; поведение при существующем файле на Windows;
- восстановление после обрыва записи (остался temp/частичный файл);
- кто и когда обновляет `saved_at`/snapshot; доступность save-callback в SketchUp API; что делать, если пользователь сохранил SKP при выгруженном плагине;
- `JSON`/`Digest::SHA256` доступность и скорость на больших данных;
- канонический hash: стабильность Float/Unicode/порядка ключей.

Митигация: SKP — единственный источник истины; JSON пишется только вне SketchUp operation по явной команде/правилу; при сбое — backup и отказ от применения; при отсутствии save-hook — фиксировать `saved_at` по явным save/export и проверять актуальность через ревизию, а не время.

### 3.8 Catalog / Component definitions (RISK-16)

Проверить:
- как загружать каталог определений в проект (встроенные SKP/DAE, генерация геометрии, `DefinitionList#load`), какая цена по размеру SKP и времени;
- совместное использование одного `Sketchup::ComponentDefinition` несколькими экземплярами и несколько проектов;
- `make_unique`, purge, переименование, изменение определения;
- поведение атрибутов экземпляра/определения при copy/paste/Save As;
- вложенные определения и трансформации, `instance_path`.

Митигация: разделить доменный `CatalogDefinition` и `Sketchup::ComponentDefinition`; хранить snapshot версии в Instance; не полагаться на имя определения как ID; определить политику поставки каталога.

### 3.9 Packaging / Runtime (RISK-18)

Проверить фактические версии Ruby и stdlib в SketchUp 2024/актуальной на Windows/macOS; доступность `json`, `digest`, `fileutils`, `tempfile`, `csv`; возможность подключения сторонних gem; ограничения на запись в каталог расширения; стратегию сборки `.rbz`. Для XLSX (если он остаётся в требованиях) — отдельно оценить зависимость или пересмотреть формат/объём.

### 3.10 Performance (RISK-19)

Определить синтетические датасеты (малый дом, большой дом, небольшой коммерческий объект) и измерить:
- открытие/сохранение SKP;
- чтение/запись AttributeDictionary и JSON;
- размещение/перемещение/удаление устройств;
- rebuild маршрутов и геометрии;
- экспорт и DRC.
Без численных порогов release gates не измеримы; пороги должен утвердить архитектор.

## 4. Чего нельзя утверждать до прототипов

- Что AttributeDictionary выдержит требуемые объёмы без chunking.
- Что Undo/Redo корректно откатывает и атрибуты, и геометрию.
- Что `persistent_id`/`guid`/`instance_path` обеспечивают восстановление ссылок во всех сценариях Save As/copy/paste.
- Что выбранный способ bridge выдерживает предполагаемые payload/dialog lifecycle.
- Что запись `.electropro` атомарна и доступна на обеих ОС.
- Что выбранный способ генерации геометрии и XLSX не требует нежелательных зависимостей.

Все эти утверждения должны быть подтверждены или опровергнуты прототипами P-01…P-12.
