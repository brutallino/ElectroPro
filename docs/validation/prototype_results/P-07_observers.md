# P-07 — Geometry Rebuild, Observers & Reconciliation

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-07 |
| Report file | `P-07_observers.md` (по требованию Phase 0.8) |
| Script directory | `prototype/P-07_geometry_rebuild/` |
| Area | Versioned `ElectroPro_Root`, subgroups, 1000 segments 2D/3D, incremental/full rebuild, guard against observer recursion, Undo/Redo, user edit detection/reconciliation |
| Scripts | `prototype/P-07_geometry_rebuild/run.rb` |
| Instructions | `prototype/P-07_geometry_rebuild/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить проекцию геометрии в маркированный/версионированный `ElectroPro_Root` с 5 подгруппами, создание 1 000 сегментов (2D и упрощённые 3D), инкрементальную перестройку 10 сегментов, отсутствие рекурсивных observer-событий при собственных изменениях (guard), delete + Undo/Redo, обнаружение ручных move/delete через observers и reconciliation без автоматического удаления/дублирования данных, сохранение пользовательской reference-геометрии при полной перестройке.

Связанные риски: **RISK-09**, **RISK-10** (и часть **RISK-04** по Undo/Redo геометрии).

Гипотеза: геометрию можно строить/перестраивать инкрементально, собственные изменения можно подавить guard-флагом, а ручные правки пользователя обнаруживаются без рекурсии и без тихой перезаписи.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; точные версии SketchUp/Ruby/CEF/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально выполнена только проверка синтаксиса `prototype/P-07_geometry_rebuild/run.rb` через Ruby 3.0.2p107 (не SketchUp Ruby).

## 4. Test Cases

1. Создание `ElectroPro_Root` с `marker=electropro_root`, `root_version`, `project_uuid`, `geometry_version` и подгрупп `Devices`, `Cable_Routes`, `Cable_3D`, `Connections`, `Annotations`.
2. Создание 1 000 сегментов (2D + упрощённые 3D) с UUID, `geometry_version`, `persistent_id`.
3. Регистрация model/entities observers (feature detection) и guard-флага; проверка, что guard-перестройка 10 сегментов не порождает необработанных observer-событий.
4. Инкрементальное обновление 10 сегментов: изменяются только целевые сущности, их `geometry_version` увеличивается; non-target `persistent_id` сохранены.
5. Удаление подмножества сегментов, Undo и Redo: проверка восстановления/повторного удаления.
6. Симуляция ручного move (без guard) и ручного delete: должны появиться неподавленные observer-события; reconciliation фиксирует расхождение, геометрия не перезаписывается автоматически.
7. Создание пользовательской reference-группы и полная перестройка 1 000 сегментов с guard: reference сохраняется, необработанных событий 0.
8. Учёт суммарных observer-событий (suppressed/unsuppressed).
9. Сохранение `P-07_geometry_rebuild_test.skp`.
10. Ручные проверки native tools (Move/Erase/Rotate/Scale) и Undo на сохранённом SKP.

## 5. Expected Results

- Root и 5 подгрупп созданы и маркированы;
- 1 000 сегментов созданы; refresh 10 сегментов затрагивает только их;
- собственные guard-перестройки дают 0 лишних observer-событий;
- Undo/Redo восстанавливает/повторяет удалённые сущности и атрибуты;
- ручные move/delete фиксируются observers/reconciliation без автоматической перезаписи и без молчаливого удаления/дублирования;
- пользовательская reference-геометрия сохраняется при полной перестройке;
- время rebuild 1 000 сегментов, число entity и размер SKP зафиксированы (ориентир Phase 0.5 ≤ 5 с, уточняется замером).

## 6. Actual Results

Реальный запуск в SketchUp **не выполнялся**. Observer callbacks, `Group#transform!`, guard-подавление, Undo/Redo и native tools не проверены.

Локальная проверка: `ruby3.0 -c prototype/P-07_geometry_rebuild/run.rb` — синтаксис OK. Это не подтверждает поведение SketchUp API. В ходе статической ревизии удалена неиспользуемая переменная `@last_sub_groups`; функциональная логика не менялась.

## 7. Measurements

Время инкрементального/full rebuild, число observer-событий, entity count и размер SKP **не получены**.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-07_geometry_rebuild/run.rb`;
- `prototype/P-07_geometry_rebuild/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-07_geometry_rebuild/<timestamp>_<platform>/result.json`;
- `.../P-07_geometry_rebuild_test.skp`;
- скриншоты Outliner/Ruby Console после ручных native-tools проверок и Undo.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Сценарий подготовлен, но главные вопросы (observer recursion, native tool event coverage, `Group#transform!`, reconciliation) остаются полностью непроверенными.
- Ручной сценарий move/delete выполняется через Ruby API с `model.start_operation`; нативная работа Move/Erase/Rotate/Scale должна быть дополнительно проверена вручную, как указано в README.
- Guard-флаг является только локальным прототипным подавлением; поведение observer-очередей и возможные асинхронные события в реальном SketchUp нужно подтвердить замерами.

## 10. Status

**Blocked** — скрипт и README подготовлены, но реальный запуск в SketchUp Pro 2024+ Windows/macOS недоступен.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-09**, **RISK-10** и часть **RISK-04** остаются **Unverified**. Результаты должны уточнить механизм reconciliation и guards без изменения ADR/Q-24.

## 12. Recommendation

1. Запустить `run.rb` в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Открыть сохранённый SKP и вручную выполнить Move/Erase/Rotate/Scale и Undo для сегментов в `ElectroPro_Root/Cable_Routes` и `Cable_3D`.
3. Сохранить `result.json`, SKP, скриншоты Outliner/Ruby Console и версии окружения.
4. Передать архитектору фактические данные по событиям observers и покрытию native tools для проектирования production reconciliation.
