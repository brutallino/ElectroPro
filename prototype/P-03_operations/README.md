# P-03 — SketchUp Operations / Undo / Redo

## Цель

Проверить `start_operation` / `commit_operation` / `abort_operation`, вложенные операции, исключения, согласованность геометрии и атрибутов при Undo/Redo и возможность монотонной `revision`.

## Запуск

1. Новая пустая модель в SketchUp Pro 2024+.
2. Ruby Console:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-03_operations/run.rb'
   ```
3. Сценарий автоматически:
   - проверяет abort при исключении;
   - создаёт группу с UUID/геометрией и revision в AttributeDictionary;
   - вызывает Undo, затем увеличивает revision, затем Redo;
   - проверяет чистую пару Undo/Redo;
   - проверяет вложенный `start_operation`;
   - выполняет 100 циклов create/undo/redo (настраивается `ELECTROPRO_P03_CYCLES`);
   - фиксирует доступные observer callbacks и события.
4. Прототип использует синхронные `Sketchup.undo` / `Sketchup.redo` (SketchUp 2021+ для redo), а при их отсутствии — fallback `Sketchup.send_action('editUndo:'/'editRedo:')`. Если Undo/Redo объективно не срабатывает, зафиксируйте это в `result.json`/отчёте и при необходимости выполните шаг вручную.

## Важно

- Скрипт намеренно записывает `revision` в AttributeDictionary, чтобы проверить, откатывает ли Undo значение ревизии.
- Если Undo уменьшает сохранённую в модели revision или новая операция уничтожает Redo, это фиксируется как фактическое ограничение API и влияние на архитектуру, без самостоятельного изменения ADR/Q.
- Observer callbacks регистрируются только если метод реально присутствует в API-классе.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипт подготовлен, не выполнялся.
