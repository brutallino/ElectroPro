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
| Report status | `Blocked` |

## 2. Objective

Проверить разделение `Sketchup::ComponentDefinition` и `ComponentInstance`, создание 5 определений и 1 000 экземпляров (960 прямых + 20 вложенных assembly-групп по 2 экземпляра), уникальность UUID экземпляров, отсутствие проектных UUID у определений, snapshot-атрибуты каталога на экземпляре, вложенные мировые координаты, save/reopen/Save As, `make_unique`, `purge_unused`, детектор дублей UUID и влияние изменения общего определения на существующие экземпляры.

Связанные риски: **RISK-16**, **RISK-08 (вложенность)**.

Гипотеза: каталог определений можно загрузить/создать в проекте, разделить Definition/Instance, сохранить независимые UUID и трансформации; snapshot экземпляра не меняется автоматически при изменении каталога.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; встроенный Ruby, точные версии SketchUp/Ruby/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально проверен синтаксис `run.rb` и `scan_duplicates.rb` через Ruby 3.0.2p107 (не SketchUp Ruby).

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

Реальный запуск в SketchUp **не выполнялся**. `make_unique`, `purge_unused`, вложенные transform, Save As и копирование определений не проверены.

Локальная проверка: `ruby3.0 -c prototype/P-09_components/run.rb` и `ruby3.0 -c prototype/P-09_components/scan_duplicates.rb` — синтаксис OK. Это не подтверждает поведение SketchUp API.

## 7. Measurements

Время создания определений/экземпляров, save/reopen/Save As и размер SKP **не получены**.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-09_components/run.rb`;
- `prototype/P-09_components/scan_duplicates.rb`;
- `prototype/P-09_components/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-09_components/<timestamp>_<platform>/result.json`;
- `P-09_catalog_components.skp`, `P-09_catalog_components_save_as.skp`;
- `manual_copy_paste_scan.json`;
- скриншоты Outliner/компонентов и Ruby Console.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- В прототип явно заложена проверка потенциально важного ограничения: изменение общего `ComponentDefinition` in-place меняет геометрию всех ссылающихся экземпляров; при этом snapshot-атрибуты экземпляра не должны меняться автоматически. Фактическое поведение требует подтверждения и влияет на политику неизменяемых версий определений.
- Неподтверждёнными остаются сохранение UUID/snapshot при `make_unique`/Save As/copy-paste и поведение вложенных transform после reopen.
- Автоматическая имитация клона покрывает обнаружение дублей, но ручной copy/paste через системный буфер SketchUp всё равно обязателен.

## 10. Status

**Blocked** — скрипты подготовлены, но реальный запуск в SketchUp Pro 2024+ Windows/macOS недоступен.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-16** и часть **RISK-08** остаются **Unverified**. Требования ADR-017/Q-03/Q-20 (разделение Definition/CatalogItem/Instance, snapshot без автоматического изменения) не пересматриваются; фактические ограничения общей `ComponentDefinition` должны быть учтены архитектором при проектировании каталога.

## 12. Recommendation

1. Запустить `run.rb` в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Выполнить ручной copy/paste экземпляра в `P-09_catalog_components.skp` и запустить `scan_duplicates.rb`.
3. Сохранить `result.json`, оба SKP, `manual_copy_paste_scan.json`, скриншоты и версии окружения.
4. Обсудить с архитектором стратегию иммутабельных версий определений, если реальное поведение общего Definition подтвердит визуальное изменение всех экземпляров.
