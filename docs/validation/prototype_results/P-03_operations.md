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
| Report status | `Blocked` |

## 2. Objective

Проверить атомарность SketchUp Operation для геометрии и `AttributeDictionary`, корректность `abort_operation` при исключении, поведение вложенных `start_operation`, Undo/Redo-согласованность (включая атрибуты, `persistent_id` и сохранённую в модели `revision`), 100 циклов create/undo/redo и доступность observer callbacks.

Связанные риски: **RISK-03**, **RISK-04**.

Гипотеза: одна SketchUp Operation атомарно объединяет `AttributeDictionary` и геометрию; abort/Undo/Redo восстанавливают согласованное состояние; механизм монотонной revision может быть реализован поверх API.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS, встроенный Ruby, отдельные прогоны платформ.

Фактическая среда: Linux x86_64, SketchUp Pro отсутствует; Ruby runtime SketchUp недоступен. Локально выполнена только проверка синтаксиса `prototype/P-03_operations/run.rb` через Ruby 3.0.2p107 (не встроенный Ruby SketchUp).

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

Реальный запуск в SketchUp **не выполнялся**. Ни один сценарий operation/Undo/Redo/observer не проверен.

Локальная проверка: `ruby3.0 -c prototype/P-03_operations/run.rb` — синтаксис OK. Это не подтверждает поведение SketchUp API.

## 7. Measurements

Измерения времени 100 циклов, количества observer-событий, поведения revision при Undo/Redo **не получены**.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-03_operations/run.rb`;
- `prototype/P-03_operations/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-03_operations/<timestamp>_<platform>/result.json` с checks, `undo_redo_scenario`, `clean_undo_redo`, `nested_operation`, `cycles`, `observer_events`;
- скриншоты/журнал Ruby Console при ошибках.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Сценарий намеренно сохраняет `revision` в `AttributeDictionary`, чтобы выявить возможный откат значения при Undo — это ожидаемый исследовательский probe, а не отклонение от ADR/Q.
- Если API откатывает revision или ломает согласованность, это должно быть зафиксировано как ограничение API и повод для архитектурного решения (например, внешний/независимый журнал revision), но не самостоятельное изменение Q-11/Q-17/Q-25.
- Поведение вложенных operations и observer-событий полностью непроверено.

## 10. Status

**Blocked** — скрипт подготовлен, но реальный запуск в SketchUp Pro 2024+ Windows/macOS недоступен.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-03** и **RISK-04** остаются **Unverified**; также затронут **OPEN-04** (механизм обнаружения Undo/Redo и монотонности revision). ADR/Q не меняются до фактических результатов.

## 12. Recommendation

1. Запустить сценарий в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Если `Sketchup.send_action('editUndo:')`/`editRedo:` не сработает, выполнить Undo/Redo вручную и зафиксировать это в отчёте.
3. Сохранить `result.json` и журнал observer-событий; проверить 100 циклов и abort.
4. Передать архитектору фактические данные по revision/Undo/Redo и nested operations для решения по OPEN-04.
