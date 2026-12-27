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
| Report status | `Partially Verified` |

## 2. Objective

Проверить проекцию геометрии в маркированный/версионированный `ElectroPro_Root` с 5 подгруппами, создание 1 000 сегментов (2D и упрощённые 3D), инкрементальную перестройку 10 сегментов, отсутствие рекурсивных observer-событий при собственных изменениях (guard), delete + Undo/Redo, обнаружение ручных move/delete через observers и reconciliation без автоматического удаления/дублирования данных, сохранение пользовательской reference-геометрии при полной перестройке.

Связанные риски: **RISK-09**, **RISK-10** (и часть **RISK-04** по Undo/Redo геометрии).

Гипотеза: геометрию можно строить/перестраивать инкрементально, собственные изменения можно подавить guard-флагом, а ручные правки пользователя обнаруживаются без рекурсии и без тихой перезаписи.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; точные версии SketchUp/Ruby/CEF/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально выполнена только проверка синтаксиса `prototype/P-07_geometry_rebuild/run.rb` через Ruby 3.0.2p107 (не SketchUp Ruby).

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T20:59:58Z): 10/10 checks PASS.**

- `ElectroPro_Root` и 5 подгрупп (`Devices`, `Cable_Routes`, `Cable_3D`, `Connections`, `Annotations`) созданы и маркированы.
- Создано 1 000 сегментов (850 2D + 150 упрощённых 3D); initial build `4.933 с`, 2 306 entity.
- Guarded incremental rebuild 10 сегментов: 5 suppressed events, 0 unsuppressed; изменены только целевые 10 сущностей, их `geometry_version=2`, non-target `persistent_id` сохранены.
- Delete subset + Undo/Redo (`Sketchup.undo`/`Sketchup.redo`): удаление, восстановление и повторное удаление — PASS.
- Симулированные user move/delete без guard: observers зафиксировали 6/8 unsuppressed событий; расхождение обнаружено reconciliation; геометрия не перезаписана автоматически.
- Полная перестройка 1 000 сегментов: `0.291 с`, 2 130 entity, пользовательская reference-группа сохранена (`persistent_id=58550`), guarded unsuppressed events = 0, suppressed = 2.
- Итого observer events: 21 (suppressed 7, unsuppressed 14; callbacks onTransactionStart/Commit/Undo/Redo).
- Save `P-07_geometry_rebuild_test.skp` 469 262 байт за 0.207 с — PASS.

## 7. Measurements

- Initial build 1000 segments: 4.933 с, 2306 entities.
- Full rebuild 1000 segments: 0.291 с, 2130 entities; user reference preserved.
- Incremental rebuild 10 segments: 0.0026 с, 5 suppressed/0 unsuppressed events.
- Observer totals: 21 (7 suppressed, 14 unsuppressed).
- SKP: 469 262 байт, save 0.207 с.

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip` → `P-07_geometry_rebuild/20261226T205958Z_x64-mswin64_140/{result.json,P-07_geometry_rebuild_test.skp}` (10/10 PASS).
- Лог `Windows_2027_run2.txt`.

## 9. Findings

- В SketchUp 2027 observers работают по duck typing: абстрактные `Sketchup::ModelObserver`/`EntitiesObserver` не показывают callback-и в `instance_methods`, но события доставляются, если объект реализует методы.
- Guard-флаг подавляет собственные события только в рамках синхронного callback; события всё равно приходят в observer и помечаются `suppressed` — это позволяет отделить собственные изменения от пользовательских.
- Симулированные move/delete через Ruby API обнаруживаются событиями onTransactionStart/Commit/Undo/Redo; reconciliation видит расхождение по UUID, не удаляя данные автоматически.
- **Не выполнены/не приложены:** ручные native tools (Move/Erase/Rotate/Scale) и Undo на сохранённом SKP, скриншоты Outliner/Ruby Console. Поэтому `Partially Verified`: без native tools нельзя считать RISK-10 закрытым полностью.
- Не проверены утечки observer-объектов/GC и поведение при загрузке модели без плагина (reconciliation при открытии).

## 10. Status

**Partially Verified (Windows 2027)** — 10/10 автоматических проверок PASS, но обязательные ручные native-tools проверки и скриншоты не подтверждены. macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-09` подтверждён на Windows 2027 (rebuild 1000 сегментов 0.29 с; reference сохранён; guard работает). `RISK-10` подтверждён для скриптовых изменений, но остаётся частично из-за отсутствия native-tools evidence. Guard должен оставаться локальным/синхронным; reconciliation обязательна при загрузке без плагина. ADR/Q-24 не менялись.

## 12. Recommendation

1. Выполнить ручные native Move/Erase/Rotate/Scale + Undo на `P-07_geometry_rebuild_test.skp` и приложить скриншоты Outliner/Console; проверить, какие observer callbacks приходят для каждого инструмента.
2. Повторить P-07 на macOS; проверить observer dispatch и native tools.
3. В production предусмотреть reconciliation при открытии модели и защиту от утечек observers.
