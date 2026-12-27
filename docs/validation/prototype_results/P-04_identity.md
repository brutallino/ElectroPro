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
| Report status | `Verified` |

## 2. Objective

Проверить разделение доменного UUID (атрибут) и `persistent_id` (геометрическая ссылка), сохранение/поиск ссылок после save/reopen и Save As, traversal вложенных `instance_path`, `model.guid` до/после Save As, delete+Undo и обнаружение дубликатов UUID при копировании/вставке.

Связанные риски: **RISK-05**, **RISK-06**, **RISK-17 (частично)**.

Гипотеза: комбинация UUID в атрибутах + `persistent_id` + `instance_path` позволяет восстановить ссылки после reopen/Save As; дубликаты UUID при copy/paste обнаруживаются отдельным сканером.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; точные версии SketchUp/Ruby/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально проверен только синтаксис `run.rb` и `scan_duplicates.rb` через Ruby 3.0.2p107.

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run4, `Windows_2027_run4`, 2026-12-26T21:37:53Z): 7/7 checks PASS; ручной copy/paste scan PASS.**

- Создано 5 `ComponentDefinition` и 1 000 `ComponentInstance`, включая 2 вложенных экземпляра в `P04_Root/P04_Nested`.
- Save в `P-04_identity_test.skp` (405 451 байт) и reopen: `persistent_id` lookup — 1000/1000 найдено за 0.0979 с, unresolved=0, duplicate_uuids=0; `observed_count=1000`.
- Nested `instance_path`: найдено 2 вложенных экземпляра с path `["P04_Root","P04_Nested"]`.
- Доменный UUID сохранён независимо от `persistent_id` (1000 уникальных persistent_id).
- Save As в `P-04_identity_save_as.skp` (405 669 байт, 0.171 с): после reopen 1000 экземпляров, 0 дублей UUID; guid изменился: `c2a0e202-...` (исходная) → `92d574c4-...` (после reopen) → `6318a1c1-...` (после Save As).
- Автоматический duplicate-probe: дублирование UUID-атрибута существующей сущности обнаружено сканером (1 группа дублей, count=2, persistent_ids `[69187, 69188]`); атрибут восстановлен после проверки.
- Delete + Undo: сущность восстановлена, UUID и `persistent_id` (`69187`) сохранены; использован синхронный `Sketchup.undo`.
- **Ручной copy/paste (run4):** в `P-04_identity_test.skp` вставлена копия `P04_Root`; `scan_duplicates.json`: `entity_count=2000`, `duplicate_count=1000` (все 1000 дочерних UUID продублированы, включая вложенные), что подтверждает обнаружение дублей при копировании группы.

## 7. Measurements

- create 1000 instances: 1.692 с; save: 0.185 с (405 451 байт); reopen: 0.681 с; `persistent_id` lookup 1000: 0.0979 с; Save As: 0.1706 с (405 669 байт).
- Ручной scan: 2000 сущностей, 1000 duplicate групп; вложенные экземпляры имеют оба пути (оригинал и копия).

## 8. Evidence

- `ElectroPro_Windows_2027_run4_evidence.zip`:
  - `P-04_identity/20261226T213753Z_x64-mswin64_140/{result.json,P-04_identity_test.skp,P-04_identity_save_as.skp}`;
  - `P-04_identity/20261226T214002Z_x64-mswin64_140/scan_duplicates.json` (ручной copy/paste).
- Архивы run2/run3 содержат исторические прогоны; run4 — финальный.

## 9. Findings

- На Windows 2027 `persistent_id` стабилен после Save/reopen и Undo; `find_entity_by_persistent_id` работает и достаточен по скорости на 1 000 сущностей (~0.1 с). `persistent_id` нельзя использовать как доменную идентичность (UUID хранится в атрибутах).
- `model.guid` **меняется** после reopen и после Save As; его нельзя использовать как стабильный идентификатор проекта; фиксировать `project_uuid` в атрибутах/JSON.
- `Sketchup.open_file` в 2027 при повторном открытии активной модели/без закрытия текущей вкладки возвращал `false`/давал 0-байтные файлы; рабочий паттерн: `model.close(true)` + `model.save` + `open_file(path, with_status: true, show_version_warning_dialog: false)` (возвращает 0 = успех).
- Copy/paste группы `P04_Root` **копирует атрибуты UUID** на все вложенные экземпляры, создавая 1000 дублей; сканер обнаруживает 100% дублей. Это подтверждает необходимость explicit reconciliation/команды «принять копию как новый объект» без автоматического удаления.
- Внутри одной операции `add_group` в модели, открытой после reopen, в одном из прогонов не сохранилась после commit (поведение SketchUp 2027/Ruby 3.4.9, требует отдельного исследования); duplicate-probe переведён на существующую сущность.

## 10. Status

**Verified (Windows 2027)** — 7/7 автоматических проверок и ручной copy/paste scan PASS. macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-05`, `RISK-06` и часть `RISK-17` для Windows 2027 подтверждены: UUID + `persistent_id` + `instance_path` работают, но `model.guid` нестабилен, а copy/paste создаёт массовые дубли UUID. Реализовать detection/reconciliation и не полагаться на `model.guid`/имя; production-политика дублей требует решения архитектора. Требования `geometry_spec.md` не изменялись.

## 12. Recommendation

1. Зафиксировать в production-алгоритме: `project_uuid` не из `model.guid`; при copy/paste — скан дублей, запрет автоматического удаления, явная команда пользователю.
2. Проверить поведение `add_group` после reopen/Save As в отдельном минимальном тесте (возможный баг SketchUp 2027).
3. Повторить P-04 на macOS.
