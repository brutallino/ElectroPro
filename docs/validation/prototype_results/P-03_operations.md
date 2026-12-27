# P-03 — SketchUp Operations / Undo / Redo

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-03 |
| Area | `start_operation` / `commit_operation` / `abort_operation`, nested operations, Undo/Redo, revision, observers |
| Scripts | `prototype/P-03_operations/run.rb` |
| Instructions | `prototype/P-03_operations/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Verified` |

## 2. Objective

Проверить атомарность SketchUp Operation для геометрии и `AttributeDictionary`, корректность `abort_operation` при исключении, поведение вложенных `start_operation`, Undo/Redo-согласованность (включая атрибуты, `persistent_id` и сохранённую в модели `revision`), 100 циклов create/undo/redo и доступность observer callbacks.

Связанные риски: **RISK-03**, **RISK-04**.

Гипотеза: одна SketchUp Operation атомарно объединяет `AttributeDictionary` и геометрию; abort/Undo/Redo восстанавливают согласованное состояние; механизм монотонной revision может быть реализован поверх API.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS, встроенный Ruby, отдельные прогоны платформ.

Фактическая среда: Linux x86_64, SketchUp Pro отсутствует; Ruby runtime SketchUp недоступен. Локально выполнена только проверка синтаксиса `prototype/P-03_operations/run.rb` через Ruby 3.0.2p107 (не встроенный Ruby SketchUp).

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

## 4. Test Cases

1. `abort_operation` после создания группы/линии/атрибутов и намеренного исключения: состояние модели до и после должно совпасть.
2. Обязательный сценарий: commit → Undo → изменение revision → Redo; фиксация фактического поведения.
3. Вложенный `start_operation`: фиксация поведения API.
4. Undo/Redo на «чистой» паре операций.
5. 100 циклов create/undo/redo (число настраивается `ELECTROPRO_P03_CYCLES`).
6. Регистрация model/entities observers с доступными callback-ами и фиксация событий транзакций.
7. Проверка, откатывает ли Undo значение `revision`, хранимое в `AttributeDictionary`, и сохраняется ли согласованность атрибутов с геометрией.

## 5. Expected Results

- После abort/исключения не остаётся ни геометрии, ни частично изменённых атрибутов;
- Undo/Redo восстанавливает состояние, включая UUID и ссылки; Redo возвращает состояние до Undo;
- поведение вложенного `start_operation` задокументировано, выбран безопасный паттерн;
- 100 циклов проходят без утечек/ошибок и оставляют согласованное состояние;
- зафиксировано, доступен ли корректный механизм монотонной `revision` при Undo/Redo.

## 6. Actual Results

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T20:53:04Z): 6/6 checks PASS.**

- `abort_operation` после намеренного исключения: состояние модели до/после совпало (геометрия, UUID-атрибут, revision) — PASS.
- Обязательный сценарий: commit группы/линии/UUID и revision=1 → `Sketchup.undo` (синхронный) → группа/геометрия/UUID удалены, `revision` откатилась `1 → 0` → bump revision=2 → `Sketchup.redo` → Redo после новой операции не восстановил старую группу (revision осталась 2). Согласованность geometry/attributes после Undo сохранена.
- Чистая пара commit(revision=10) → Undo (revision откатилась к 3, группа удалена) → Redo (группа и UUID восстановлены, revision снова 10) — PASS.
- Вложенный `start_operation`: `outer_started → inner_started → inner_committed → outer_committed`, оба атрибута сохранились — поведение зафиксировано.
- 100 циклов create/undo/redo: `failures_count = 0`.
- Observers: зарегистрированы model и entities; model observer получил 416 событий (onTransactionStart/Commit/Undo/Redo), entities observer — 317 событий; транзакционные callback-и реально приходят.
- `Sketchup.undo` / `Sketchup.redo` работают синхронно; `Sketchup.send_action('editUndo:')` в первом прогоне был асинхронным и не подходил для синхронных проверок (исправлено в harness).

## 7. Measurements

- 100 циклов Undo/Redo: 0 ошибок; длительность не измерялась отдельно (выполняется синхронно в одном прогоне).
- Observer events: model 416, entities 317 (включая onTransactionStart/Commit/Undo/Redo).
- Revision probe: `after_commit=1`, `after_undo=0` (`revision_dropped_on_undo=true`), `after_bump=2`; clean pair `after_commit=10`, `after_undo=3`, `after_redo=10`.

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip` → `P-03_operations/20261226T205304Z_x64-mswin64_140/result.json` (6/6 PASS, observations, observer_events, cycles).
- Лог `Windows_2027_run2.txt` (успешный `load` и запись result.json).

## 9. Findings

- **Критично для Q-11/Q-25:** `revision`, хранимая в `AttributeDictionary`, откатывается вместе с операцией при Undo; новая операция после Undo очищает Redo-стек. Следовательно, монотонная revision не может храниться только внутри undoable-атрибута модели; нужен внешний/компенсирующий механизм (например, отдельный append-only журнал/стор вне undo-стека или фиксация новой revision как отдельной операции с явной политикой Redo). Это требует решения архитектора (OPEN-04), не изменено самостоятельно.
- `abort_operation`, commit, Undo/Redo геометрии и `persistent_id`/UUID в чистой паре работают согласованно; 100 циклов прошли без ошибок.
- Вложенные `start_operation` технически выполняются и коммитятся, но архитектурно внутренние сервисы не должны открывать вложенные операции; это подтверждает необходимость transaction manager.
- Observers в Ruby API 2027 — duck-typed: абстрактные классы не отдают callbacks через `instance_methods`, но события реально доставляются при наличии методов; callback-и транзакций приходят.
- Не проверены вызовы команд из `UI.start_timer`/HtmlDialog callback в рамках P-03 (проверка ограничена автоматическим сценарием).

## 10. Status

**Verified (Windows 2027)** — 6/6 проверок PASS; выявлено архитектурно значимое поведение revision при Undo/Redo (OPEN-04). macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-03` подтверждён для Windows 2027 (abort/commit атомарны в проверенных сценариях); `RISK-04` подтверждён для геометрии/атрибутов/UUID, но **выявлено ограничение монотонности revision** при хранении в модели. Требуется решение архитектора по OPEN-04 (внешний журнал revision/idempotency, политика Undo/Redo, запрет вложенных operations). ADR/Q не пересматривались.

## 12. Recommendation

1. Зафиксировать в architecture/OPEN-04 механизм монотонной revision вне undoable-атрибута и правило «новая операция после Undo очищает Redo».
2. Добавить отдельный прототип/проверку вызова команды из `UI.start_timer` и HtmlDialog callback (Phase 0.8 coverage gap).
3. Повторить P-03 на macOS; проверить observer callbacks и `Sketchup.undo`/`redo` на другой платформе.
