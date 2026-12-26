# P-05 — Sidecar Persistence / Atomic Writes

## Цель

Проверить `.electropro/`, `manifest.json`, раздельные JSON-файлы, canonical JSON/hash, атомарную запись temp → validation → rename, обработку ошибок и Unicode/кириллических путей.

## Запуск

1. Новая пустая модель SketchUp Pro 2024+.
2. Ruby Console:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-05_persistence/run.rb'
   ```
3. Скрипт работает только в новом каталоге `docs/validation/prototype_results/evidence/P-05_persistence/...` (или `ELECTROPRO_PROTO_RESULTS_DIR`).
4. Дополнительно на Windows:
   - проверить UNC/сетевой путь, задав `ELECTROPRO_P05_UNC_PATH`;
   - проверить замену существующего файла при rename;
   - проверить поведение при отсутствии прав.
5. Дополнительно на macOS: проверить права, кириллицу и rename.
6. Полный перезапуск SketchUp: после выполнения скрипта закрыть и снова открыть SketchUp с тем же тестовым проектом и убедиться, что `.electropro` и sync-состояние читаются без потери данных.

## Обязательный сценарий

1. Создать валидный snapshot.
2. Изменить данные.
3. Начать экспорт.
4. Имитировать ошибку перед rename.
5. Проверить старый snapshot.
6. Повторить экспорт.
7. Проверить новый snapshot и sync state.

Скрипт автоматически выполняет этот сценарий и записывает `result.json`.

## Важно

- Внешние файлы не пишутся внутри `model.start_operation`.
- Все output-пути проверяются на нахождение внутри нового run-каталога; существующие файлы не перезаписываются, кроме специального теста atomic replace в новом каталоге.
- Числовой canonical hash в прототипе является черновиком; окончательные правила проверяются в P-05/P-10 и утверждаются архитектором.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипт подготовлен, не выполнялся.
