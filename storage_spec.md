# Storage Specification

Версия: Phase 0.7 consolidated (Q-11–Q-15, Q-25). Нормативные принципы: ADR-003, ADR-006, ADR-007.

## 1. Источники истины и границы

- **SKP** — авторитетный источник текущего состояния проекта.
- **JSON snapshot** — переносимый, версионируемый снимок для обмена, резервного копирования, интеграций и восстановления.
- Внешняя папка `.electropro/` — рабочая/обменная область snapshot, не второй источник истины.
- SKP и JSON не редактируются независимо с автоматической перезаписью друг друга.
- JSON никогда не импортируется автоматически поверх SKP; импорт/восстановление — только явное действие пользователя с проверками и backup.

## 2. Физическое хранение в SKP

Использовать `AttributeDictionary` с пространством имён `ElectroPro_Data` (доменные данные) и `ElectroPro_Sync` (служебные метаданные синхронизации).

### 2.1 Запрет монолита

Не хранить всю базу в одном JSON-атрибуте. Логические записи хранятся раздельно:
- записи типов/доменов;
- manifest/index (небольшой model-level словарь);
- geometry references (отдельный индекс/атрибуты на геометрии);
- chunks для крупных наборов.

Физические параметры chunking (размер chunk, число записей, ключи) подлежат проверке прототипами P-02/P-10. До получения результатов используется конфигурируемая схема chunking; численные пороги не считаются подтверждёнными.

### 2.2 Logical records

Рекомендуемые группы записей (соответствуют владельцам из `data_model.md`):
- `project_metadata`
- `buildings`, `floors`, `zones`, `spaces`, `zone_spaces`
- `catalog_items`, `component_definitions` (включая catalog snapshot metadata/версию каталога)
- `component_instances`, `terminals`, `protection_devices`
- `circuits`, `electrical_panels`, `panel_circuit_links`, `circuit_protection_links`
- `routes`, `segments`, `nodes`
- `cable_runs`, `cable_cores`, `conduit_runs`, `cable_installation_sections`
- `electrical_connections`, `control_connections`
- `standards_profiles`
- `geometry_refs` (индекс ссылок; сами entity-атрибуты могут дублировать UUID-маркер для восстановления)

Каждая самостоятельно идентифицированная запись содержит общий конверт из `data_model.md` §2 и tombstones (`deleted`, `deleted_at`, `deleted_revision`). Запись специализации `protection_devices` не вводит второй UUID: её ключ — `instance_uuid`, совпадающий с `ComponentInstance.entity_uuid`; `Device` отдельной записью не хранится (проекция `ComponentInstance`).

### 2.3 Manifest/index в SKP

Model-level manifest выбирается по ключу `manifest` в `ElectroPro_Data`. Минимальные поля:
- `project_uuid`
- `schema_version` — версия логической схемы данных
- `storage_format_version` — версия физического chunk-макета SKP
- `revision` — проектная ревизия
- `app_version`
- `saved_at` — время последнего успешного сохранения SKP (ISO-8601 UTC)
- `updated_at` — время последней успешно завершённой изменяющей пользовательской операции
- `content_hash` — SHA-256 канонического представления содержимого (см. §4)
- `record_counts` — счётчики активных и tombstone-записей
- `chunk_index` — карта `record_type → [chunk keys]`
- `last_purged_revision` / служебные счётчики purge
- `sync_metadata_ref` или дублирование ключевых полей sync-state

`ElectroPro_Sync` содержит служебное состояние (не доменная сущность, не входит в доменную revision и не учитывается как пользовательская команда):
- `sync_state` — `SYNCED | SKP_DIRTY | EXPORTING | SYNC_ERROR`
- `last_synced_revision`, `last_synced_hash`
- `last_sync_path`, `last_sync_timestamp`
- `last_sync_error` (код/сообщение/время)
- `sync_state_revision` — диагностический счётчик изменения служебного состояния

Запись служебных sync-полей в модель допускается только как внутренние системные метаданные и не должна изменять доменные данные, `Project.revision` или `updated_at`.

## 3. JSON snapshot

### 3.1 Структура

```text
House_Project/
├── House_Project.skp
└── .electropro/
    ├── manifest.json
    ├── data/
    │   ├── project.json
    │   ├── spatial.json
    │   ├── catalog.json
    │   ├── components.json
    │   ├── electrical.json
    │   ├── routing.json
    │   ├── cable.json
    │   ├── connections.json
    │   └── standards.json
    │   # для больших типов: <domain>.<NNNN>.json (chunks)
    ├── backups/
    └── exports/
```

Логическая структура данных едина независимо от количества файлов: каждая запись имеет общий конверт и одинаковые `entity_type`/поля. Физическое хранение разделено на `manifest.json` и доменные файлы/chunks.

`manifest.json`:
- `project_uuid`
- `schema_version`
- `revision`
- `content_hash`
- `timestamp` — время создания snapshot (UTC ISO-8601), не `saved_at`
- `app_version`
- `exported_by`/`tool_version` (информационно)
- `record_counts`
- `files` / `chunks`: массив/карта относительных путей, record type, count, sha256 файла
- `tombstone_counts`
- `catalog_version`

`project.json` и доменные файлы содержат записи; `manifest.json` не дублирует весь домен.

### 3.2 Canonical JSON и content_hash

- Кодировка UTF-8 без BOM; ключи сортируются лексикографически; отсутствие незначащих пробелов; массивы сохраняют порядок.
- Числа сериализуются Ruby `JSON.generate`-совместимо; для Float запрещены NaN/Infinity; доменные длины координат — фиксированная точность в мм (до 0.001 мм) с нормализацией `-0.0 → 0.0`.
- Временные метки — UTC ISO-8601 с секундами/миллисекундами фиксированного формата; строки Unicode NFC.
- Null-поля и пустые коллекции сериализуются явно по единой схеме (отсутствующее nullable-поле эквивалентно `null` только если это предусмотрено схемой).
- `content_hash` = SHA-256 канонического представления логического содержимого проекта. В hash входят: все доменные записи (включая tombstones), `project_uuid`, `schema_version`, версия каталога и активный standards profile. `revision` хранится в `manifest.json` отдельно и не смешивается с hash содержимого. Исключаются нестабильные storage-поля: `saved_at`, `timestamp` экспорта, sync state, `content_hash` и служебные логи.
- Одинаковое логическое содержимое даёт одинаковый hash независимо от порядка файлов/ключей; изменение любого значимого доменного поля меняет hash. Точные правила проверяются P-05.

### 3.3 Schema version и миграции

- `schema_version` — версия логической схемы (независима от `api_version` bridge и `storage_format_version`).
- Несовместимая `schema_version` запрещает автоматическую перезапись/импорт.
- Миграции выполняются явно, последовательно, идемпотентно, с backup перед изменением и восстановлением при ошибке.
- Миграция увеличивает `schema_version`; изменения модели данных документируются и сопровождаются тестами.

## 4. Tombstones, timestamps, revision

- Tombstones обязательны для всех доменных сущностей:
  - `deleted=true`, `deleted_at`, `deleted_revision`.
  - Удаление не уничтожает UUID.
  - Sync/импорт старого snapshot не восстанавливает удалённую сущность (tombstone в SKP/newer revision имеет приоритет).
  - Физическое удаление — только контролируемый purge (явная команда/ревизия, с обновлением manifest и counters).
  - Undo удаления восстанавливает сущность, сбрасывает tombstone-поля и создаёт новую ревизию.
- Timestamps (Q-25):
  - `Project.created_at` — один раз при создании проекта; не меняется.
  - `Project.updated_at` — после каждой успешной пользовательской операции, изменившей данные проекта, включая Undo/Redo.
  - `updated_at` сущности — при изменении сущности.
  - `saved_at` — только после успешного сохранения SKP; не обновляется при открытии/просмотре или только внешнем JSON.
  - `exported_at`/`timestamp` snapshot — время экспорта; не влияет на `saved_at` и ревизию SKP.
- Revision (Q-11):
  - `Project.revision` монотонно возрастает и никогда не уменьшается.
  - Успешная пользовательская операция, изменившая данные, создаёт новую ревизию; Undo/Redo также создают новую ревизию.
  - Ошибка/abort не меняет ревизию.
  - Открытие/просмотр не увеличивает ревизию.
  - Внешнее изменение JSON не меняет ревизию SKP.
  - Наблюдатели не создают ревизии самостоятельно.

## 5. Undo/Redo и границы транзакций

- Одна пользовательская команда соответствует одной SketchUp Operation (§ `api_contracts.md`).
- Внутренние сервисы не открывают вложенные операции; при ошибке выполняется abort.
- Undo/Redo должны согласованно восстанавливать доменные данные и геометрию; каждое Undo/Redo создаёт новую проектную ревизию.
- Внешние файловые операции запрещены внутри SketchUp Operation (Q-15). Геометрия, атрибуты и внутренние данные модели изменяются внутри Operation; внешняя persistence (JSON/backup/export) выполняется отдельно после завершения Operation.
- После успешной команды SKP-состояние новее последнего JSON → sync state становится `SKP_DIRTY` (если snapshot существовал) или остаётся `SKP_DIRTY` для невыгруженного проекта.
- Undo/Redo не откатывают внешний JSON автоматически: после Undo/Redo snapshot остаётся прежним, а состояние становится `SKP_DIRTY` (или конфликт `SYNC_ERROR`, если внешний snapshot изменён).
- Механизм детектирования Undo/Redo и сохранения монотонности revision при откате Operation требует проверки в SketchUp API (RISK-03/RISK-04, P-03/P-07). До проверки нельзя утверждать, что выбранный способ работает.

## 6. Sync state machine SKP ↔ JSON (Q-14)

Состояния:
- `SYNCED` — SKP и последний валидный snapshot эквивалентны: совпадают `project_uuid`, `revision`, `content_hash`; незавершённых/частичных файлов нет.
- `SKP_DIRTY` — SKP содержит изменения, ещё не отражённые в snapshot (новая ревизия/новая модель/после Undo/Redo/после изменения только SKP); требуется экспорт.
- `EXPORTING` — выполняется атомарная запись snapshot; состояние временное.
- `SYNC_ERROR` — ошибка/неоднозначность/конфликт, требующие внимания пользователя: нечитаемый/повреждённый snapshot, несовместимая schema_version, конфликт revision/content_hash, внешний JSON новее/изменён независимо, сбой записи/валидации.

Переходы и правила:
1. Новый проект без snapshot: `SKP_DIRTY`; экспорт по явной команде переводит `EXPORTING → SYNCED`.
2. Успешная изменяющая операция/Undo/Redo: `SYNCED` или `SKP_DIRTY` → `SKP_DIRTY`.
3. Явный export: `SKP_DIRTY`/`SYNC_ERROR` → `EXPORTING`; успешная валидация и atomic rename → `SYNCED`; ошибка → `SYNC_ERROR` (SKP не изменяется, частичный JSON не остаётся).
4. Если SKP новее JSON (`SKP.revision > manifest.revision` или hash не совпадает при неизменном внешнем snapshot): предложить экспорт; состояние `SKP_DIRTY`.
5. Если JSON новее SKP (`manifest.revision > SKP.revision`) или независимо изменён: автоматический импорт запрещён; состояние `SYNC_ERROR`/конфликт, требуется явное решение пользователя.
6. Разные `project_uuid` — разные проекты; автоматический sync запрещён; возможен только отдельный сценарий импорта как копии/слияния при поддержке.
7. Несовместимая `schema_version` — `SYNC_ERROR`, автоматическая перезапись запрещена; только явная миграция.
8. Конфликт `revision`/`content_hash` требует решения пользователя; **нельзя выбирать копию только по большей revision**.
9. Ошибка внешней записи переводит проект в `SKP_DIRTY` (если SKP валиден и нужен повторный экспорт) или `SYNC_ERROR` (частичный/нечитаемый/конфликтный snapshot); повторная синхронизация не повторяет пользовательскую команду (см. idempotency, `api_contracts.md`).
10. Sync state сохраняется в `ElectroPro_Sync` SKP и восстанавливается после перезапуска SketchUp: при открытии сопоставить `sync_state`, `last_synced_revision`, `last_synced_hash` с manifest на диске и текущим SKP. Незавершённый `EXPORTING`/temp-файлы после аварии трактуются как `SYNC_ERROR`, если валидный snapshot не подтверждён; старый валидный snapshot не повреждается.
11. `updated_at`/`revision`/`saved_at` изменяются по правилам §4; sync state и внешний JSON сами по себе не создают проектную ревизию.
12. Автоматическая фоновая перезапись JSON после каждой операции не является обязательной; политика экспорта — явная команда или контролируемое действие пользователя. Любая попытка экспорта должна следовать state machine.

### 6.1 Восстановление/импорт snapshot

- Импорт/restore — явная операция с проверкой schema, project_uuid, revision, content_hash и backup текущего состояния.
- Импорт не принимает snapshot с более старой ревизией поверх более новой без решения пользователя; более новая ревизия JSON также не применяется автоматически.
- Восстановление изменяет SKP через controlled transaction/команды; при ошибке — abort/rollback изменений модели.
- После восстановления создаётся новая ревизия SKP (ревизия не уменьшается), состояние `SKP_DIRTY` до успешного экспорта.
- Восстановление внешнего JSON само по себе не является успешным сохранением SKP.

## 7. Atomic write, backup, ошибки

- JSON пишется во временный файл в той же директории, затем flush/close, валидация schema/hash/JSON, и atomic rename.
- Перед restore/миграцией/перезаписью создаётся backup предыдущего валидного состояния в `backups/`.
- При сбое на любом этапе старый валидный snapshot остаётся нетронутым; временные/частичные файлы удаляются/игнорируются; состояние отражает `SYNC_ERROR`/`SKP_DIRTY`.
- Не считать успешную запись JSON доказательством успешного сохранения SKP; `saved_at` обновляется только после успешного сохранения SKP.
- Ограничения и ошибки файловой системы (права, пути с Unicode, Windows atomic rename, macOS sandbox, unsaved model, Save As) — RISK-11/RISK-12/RISK-13; до прототипа P-05 поведение считается непроверенным.

## 8. Открытые технические проверки (не архитектурные решения)

- Лимиты AttributeDictionary, chunking и влияние на save/open — P-02/P-10 (RISK-01, RISK-02, RISK-19).
- Undo/Redo и abort для атрибутов/геометрии, детектирование Undo/Redo — P-03/P-07 (RISK-03, RISK-04).
- `persistent_id`/`instance_path` после reopen/Save As/copy-paste — P-04 (RISK-05, RISK-06).
- Atomic rename и sidecar на Windows/macOS — P-05 (RISK-11, RISK-12).
- JSON/hash производительность — P-05/P-10 (RISK-13).
- Save/Save As observers и `saved_at` — P-04/P-05 (RISK-17).
- Явное наличие кодов ошибок/структур в API — `api_contracts.md`, `bridge_spec.md`.

Все перечисленные риски сохраняют статус **Unverified** до выполнения прототипов.
