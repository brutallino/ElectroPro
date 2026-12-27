# P-09 — Component Definition/Instance & Catalog Loading

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-09 |
| Area | `ComponentDefinition` / `ComponentInstance`, 5 definitions & 1000 instances, UUID separation, snapshots, save/reopen/Save As, nested transforms, `make_unique`, purge, copy/paste |
| Scripts | `prototype/P-09_components/run.rb`, `prototype/P-09_components/scan_duplicates.rb` |
| Instructions | `prototype/P-09_components/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Partially Verified` |

## 2. Objective

Проверить разделение `Sketchup::ComponentDefinition` и `ComponentInstance`, создание 5 определений и 1 000 экземпляров (960 прямых + 20 вложенных assembly-групп по 2 экземпляра), уникальность UUID экземпляров, отсутствие проектных UUID у определений, snapshot-атрибуты каталога на экземпляре, вложенные мировые координаты, save/reopen/Save As, `make_unique`, `purge_unused`, детектор дублей UUID и влияние изменения общего определения на существующие экземпляры.

Связанные риски: **RISK-16**, **RISK-08 (вложенность)**.

Гипотеза: каталог определений можно загрузить/создать в проекте, разделить Definition/Instance, сохранить независимые UUID и трансформации; snapshot экземпляра не меняется автоматически при изменении каталога.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; встроенный Ruby, точные версии SketchUp/Ruby/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально проверен синтаксис `run.rb` и `scan_duplicates.rb` через Ruby 3.0.2p107 (не SketchUp Ruby).

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

## 4. Test Cases

1. Создание 5 `ComponentDefinition` и 1 000 `ComponentInstance` (включая вложенные assembly-группы); проверка количества и ссылок на все 5 определений.
2. Уникальность UUID у всех 1 000 экземпляров; отсутствие `entity_uuid`/`project_uuid` в определениях.
3. Наличие snapshot-атрибутов экземпляра (`catalog_version_snapshot`, `catalog_name_snapshot`, `definition_template_key`) и `template_key` определения.
4. Вложенные трансформации: расчёт мировых координат по transform группы и локальному transform экземпляра, допуск 0,01 мм.
5. Save в новый SKP, reopen, проверка количества, UUID, связей Instance↔Definition и вложенных transform.
6. Имитация изменения общего `ComponentDefinition` (геометрия, версия, имя): проверка, что snapshot-атрибут экземпляра не меняется автоматически, а явная команда меняет snapshot только выбранного экземпляра.
7. `make_unique`: сохранение UUID/snapshot и изоляция определения выбранного экземпляра при сохранении связи sibling со старым определением.
8. `purge_unused`: удаление orphan-определения без поломки ссылок используемых экземпляров.
9. Save As + reopen: сохранение карты идентификаторов и вложенных transform.
10. Автоматический сценарий клона с копированием атрибутов + ручной copy/paste с `scan_duplicates.rb`.
11. Ручная проверка Save As через меню SketchUp и визуального изменения общего определения.

## 5. Expected Results

- 1 000 экземпляров из 5 определений; каждый экземпляр имеет уникальный UUID; Definition не содержит проектных UUID;
- после save/reopen и Save As связи Instance↔Definition, UUID и вложенные мировые координаты сохраняются (ошибка ≤ 0,01 мм);
- изменение каталога/определения не меняет snapshot-атрибуты экземпляров без явной команды;
- `make_unique` не меняет UUID/snapshot и корректно изолирует определение;
- `purge_unused` не ломает используемые связи;
- детектор находит дубли UUID при копировании/вставке;
- зафиксировано фактическое поведение общей геометрии `ComponentDefinition` (визуальное изменение всех экземпляров — ограничение API, влияющее на политику версионирования).

## 6. Actual Results

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T21:02:05Z): 12/12 checks PASS.**

- 5 определений и 1 000 экземпляров (960 прямых + 20 assembly-групп × 2 вложенных) созданы; 1000 уникальных UUID экземпляров; определения не содержат `entity_uuid`/`project_uuid`.
- Snapshot-атрибуты экземпляров и `template_key` определений присутствуют; nested transforms 40/40 без расхождений (`max_error_mm=0.0`).
- Initial save: 413 104 байта за 0.186 с; reopen: 0.726 с; после reopen 1000 instances, 1000 уникальных UUID, 5 определений; nested transforms 0 ошибок.
- Изменение общего `ComponentDefinition` in-place: геометрия определения 3→4 entities, все 200 общих экземпляров видят изменение геометрии; snapshot-атрибуты автоматически не изменились; явная команда изменила snapshot только выбранного экземпляра (version 2).
- `make_unique`: target получил новое определение `..._probe#1`, sibling остался на старом; UUID/snapshot/transform сохранены (`origin delta=0.0`).
- `purge_unused`: orphan определение удалено (`orphan_removed=true`), используемые ссылки не сломаны (0 broken).
- Save As: `P-09_catalog_components_save_as.skp` 271 343 байта за 0.162 с; после reopen 1000 instances, 1000 уникальных UUID, nested transforms max error 0.0.
- Автоматический duplicate-detector: simulated clone с копированием атрибутов обнаружен (1 duplicate group, count=2).
- **Ручной copy/paste scan (run2):** `manual_copy_paste_scan.json` на свежем `P-09_catalog_components.skp`: `instance_count=1000`, `unique_uuid_count=1000`, `duplicate_group_count=0`. Т.е. ручная вставка либо не создала дубль атрибутов, либо не была фактически выполнена; подтвердить ручной copy/paste дублей не удалось.
- **Не выполнены/не приложены:** Save As через меню SketchUp, визуальная проверка общего Definition/скриншоты Outliner.

## 7. Measurements

- definitions: 5 за 0.0106 с; instances: 1000 за 4.248 с.
- Initial save: 413 104 байта, 0.186 с; initial open: 0.726 с.
- Save As: 271 343 байта, 0.162 с; nested max error 0.0 (initial/after reopen/after Save As).
- Catalog mutation: shared instances before/after = 200/200; definition geometry 3→4; snapshot remained 1 until explicit command.
- Make unique: original definition `P09_Definition_00_catalog_v2_probe` → target `P09_Definition_00_catalog_v2_probe#1`; UUID preserved, snapshot preserved, transform delta 0.0.
- Purge: orphan removed true, broken links 0.

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip`:
  - `P-09_components/20261226T210205Z_x64-mswin64_140/{result.json,P-09_catalog_components.skp,P-09_catalog_components_save_as.skp}` (12/12 PASS);
  - `P-09_components/20261226T210356Z_x64-mswin64_140/manual_copy_paste_scan.json` (1000 instances, 0 duplicates).
- Скриншоты/меню Save As не приложены.

## 9. Findings

- Разделение Definition/Instance, UUID, snapshot-атрибуты, `make_unique`, `purge_unused`, Save As и nested transforms в SketchUp Pro 2027 работают по проверенным сценариям.
- **Подтверждено ограничение API:** изменение общего `ComponentDefinition` in-place визуально меняет геометрию всех 200 ссылающихся экземпляров, даже если snapshot-атрибуты экземпляра не меняются автоматически. Для ADR-017/Q-03/Q-20 нужна политика неизменяемых версий каталога/определений: обновление каталога должно создавать новое определение, а не менять существующее in-place. Требуется решение архитектора.
- Автоматический клон с копированием атрибутов обнаруживается сканером (duplicate count=2); ручной copy/paste scan в run2 показал 0 дублей на 1000 экземплярах, поэтому ручное поведение системного буфера SketchUp не подтверждено (в отличие от P-04, где ручная вставка `P04_Root` дала 1000 дублей).
- `purge_unused` возвращает DefinitionList и корректно удаляет orphan; `make_unique` сохраняет UUID/snapshot/transform.
- `Sketchup.open_file`/Save As в 2027 требуют закрытия текущей модели и версионной сигнатуры (подтверждено и в P-09: open_result=0, файлы ненулевые).

## 10. Status

**Partially Verified (Windows 2027)** — 12/12 автоматических проверок PASS, но ручной copy/paste дублей не подтверждён (0 дублей) и не выполнена ручная проверка Save As через меню/визуальная проверка; macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-16` и часть `RISK-08` подтверждены для автоматических сценариев Windows 2027. Критичное архитектурное следствие: общая `ComponentDefinition` in-place мутирует все экземпляры — нужна стратегия иммутабельных версий определений каталога (новый Definition на версию, snapshot на Instance), согласованная с архитектором. ADR-017/Q-03/Q-20 не изменялись.

## 12. Recommendation

1. Выполнить ручной copy/paste экземпляра в `P-09_catalog_components.skp` (с подтверждённым увеличением count до 1001 в Outliner) и `scan_duplicates.rb`; отдельно проверить Save As через меню.
2. Согласовать политику иммутабельных версий `ComponentDefinition`/каталога с архитектором.
3. Повторить P-09 на macOS.
