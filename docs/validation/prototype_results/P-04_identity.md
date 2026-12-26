# P-04 — Identity / Persistent ID / Save As

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-04 |
| Area | Domain UUID, `persistent_id`, `instance_path`, `model.guid`, Save As, copy/paste duplicate detection |
| Scripts | `prototype/P-04_identity/run.rb`, `prototype/P-04_identity/scan_duplicates.rb` |
| Instructions | `prototype/P-04_identity/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить разделение доменного UUID (атрибут) и `persistent_id` (геометрическая ссылка), сохранение/поиск ссылок после save/reopen и Save As, traversal вложенных `instance_path`, `model.guid` до/после Save As, delete+Undo и обнаружение дубликатов UUID при копировании/вставке.

Связанные риски: **RISK-05**, **RISK-06**, **RISK-17 (частично)**.

Гипотеза: комбинация UUID в атрибутах + `persistent_id` + `instance_path` позволяет восстановить ссылки после reopen/Save As; дубликаты UUID при copy/paste обнаруживаются отдельным сканером.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; точные версии SketchUp/Ruby/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально проверен только синтаксис `run.rb` и `scan_duplicates.rb` через Ruby 3.0.2p107.

## 4. Test Cases

1. Создание 5 `ComponentDefinition` и 1 000 `ComponentInstance` с UUID и вложенной группой; проверка количества.
2. Save в новый SKP, reopen, поиск по `persistent_id` и восстановление соответствия UUID↔entity.
3. Traversal вложенного `instance_path` после reopen.
4. Проверка сохранения доменного UUID независимо от `persistent_id`.
5. Save As в новый SKP: сохранение карты идентификаторов, отсутствие дублей UUID.
6. Фиксация `model.guid` до и после Save As.
7. Delete + Undo: восстановление геометрии и UUID.
8. Встроенный сценарий дублирования атрибутов + `scan_duplicates.rb` для ручного copy/paste `ElectroPro_Root` в SKP.
9. Ручная вставка скопированного `P04_Root` и запуск `scan_duplicates.rb`.

## 5. Expected Results

- После save/reopen 100% из 1 000 ссылок восстановлены по `persistent_id` (или зафиксировано фактическое время/необходимость индексации);
- `instance_path` корректно разрешается до вложенных сущностей;
- Save As сохраняет карту идентификаторов; поведение `model.guid` зафиксировано;
- delete+Undo восстанавливает связь UUID↔entity;
- детектор находит 100% созданных тестом дублей UUID, включая ручной copy/paste; молчаливое удаление дублей не выполняется.

## 6. Actual Results

Реальный запуск в SketchUp **не выполнялся**. Поведение `persistent_id`, `model.guid`, `instance_path` и copy/paste не проверено.

Локальная проверка: `ruby3.0 -c prototype/P-04_identity/run.rb` и `ruby3.0 -c prototype/P-04_identity/scan_duplicates.rb` — синтаксис OK. Это не является проверкой API.

## 7. Measurements

Время поиска 1 000 ссылок и другие runtime-метрики **не получены**.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-04_identity/run.rb`;
- `prototype/P-04_identity/scan_duplicates.rb`;
- `prototype/P-04_identity/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-04_identity/<timestamp>_<platform>/result.json`;
- `.../P-04_identity_test.skp`;
- `.../manual_copy_paste_scan.json` после ручного copy/paste и запуска `scan_duplicates.rb`.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Скрипт разделяет автоматическую проверку дублей и ручной copy/paste сценарий; отдельный `scan_duplicates.rb` предназначен для запуска на сохранённом SKP после ручной вставки.
- Неподтверждённым остаётся главный вопрос: сохраняется ли `persistent_id` и разрешается ли `instance_path` после save/reopen/Save As в SketchUp 2024+.
- Поведение `model.guid` при Save As неизвестно; код только фиксирует фактические значения, не делает выводов заранее.

## 10. Status

**Blocked** — скрипты подготовлены, но целевая среда SketchUp Pro 2024+ Windows/macOS недоступна.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-05**, **RISK-06** и часть **RISK-17** остаются **Unverified**. Требования `geometry_spec.md` (UUID — идентичность, `persistent_id` — геометрическая ссылка) не меняются; результаты должны уточнить стратегию индексации и обработки дублей.

## 12. Recommendation

1. Выполнить `run.rb` в новой пустой модели SketchUp Pro 2024+ на Windows и macOS.
2. Открыть сохранённый `P-04_identity_test.skp`, вставить скопированный `P04_Root`, выполнить `scan_duplicates.rb`.
3. Сохранить `result.json`, `manual_copy_paste_scan.json`, скриншоты и версии окружения.
4. По фактическим результатам решить, нужна ли собственная индексация `persistent_id` и каков безопасный UX/алгоритм для дублей UUID (согласовать с архитектором).
