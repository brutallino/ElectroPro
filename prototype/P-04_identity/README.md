# P-04 — Identity / Persistent ID / Save As

## Цель

Проверить различие доменного UUID и `persistent_id`, `instance_path`, `model.guid`, Save As, reopen, Undo/Redo, copy/paste и обнаружение дублей UUID.

## Запуск

1. Новая пустая модель SketchUp Pro 2024+.
2. Ruby Console:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-04_identity/run.rb'
   ```
3. Скрипт создаёт 5 Definition, 1 000 ComponentInstance, вложенную группу, сохраняет и открывает SKP, проверяет `persistent_id` lookup, делает Save As и проверяет карту идентификаторов, выполняет delete+Undo и проверяет детектор дублей.
4. **Ручная проверка copy/paste:** откройте созданный `P-04_identity_test.skp`, выделите группу `P04_Root`, скопируйте и вставьте её (Ctrl+C/Ctrl+V или Cmd+C/Cmd+V), затем выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-04_identity/scan_duplicates.rb'
   ```
   Результат `scan_duplicates.json` должен показать дубли UUID, если атрибуты копируются вместе с геометрией.
5. Отдельно фиксируйте `model.guid`, `persistent_id` до/после Save As и reopen.

## Важно

- `persistent_id` используется только как ссылка на геометрию; UUID хранится в атрибутах.
- Скрипт не перезаписывает существующие файлы.
- Критерий 100% находится в отчёте; фактический результат фиксируется без подгонки.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипт подготовлен, не выполнялся.
