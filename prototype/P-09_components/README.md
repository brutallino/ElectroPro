# P-09 — Component Definition/Instance & Catalog Loading

## Цель

Проверить разделение `ComponentDefinition` / `ComponentInstance`, загрузку 5 определений и 1000 экземпляров (включая вложенные), сохранение и reopen, `make_unique`, purge, Save As, copy/paste и независимость snapshot-атрибутов экземпляра от изменений каталога.

## Запуск

1. Запустите SketchUp Pro 2024+ с **новой пустой моделью**.
2. В Ruby Console выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-09_components/run.rb'
   ```
3. Скрипт создаёт `ElectroPro_Root/Devices`, 5 определений, 1000 экземпляров (960 прямых + 20 вложенных assembly-групп по 2 экземпляра), сохраняет `P-09_catalog_components.skp`, открывает его, проверяет вложенные трансформации, имитирует изменение каталога, проверяет `make_unique`, purge, делает Save As и проверяет детектор дублей.
4. Результаты пишутся в `docs/validation/prototype_results/evidence/P-09_components/<timestamp>_<platform>/result.json`.

## Ручные проверки

1. Откройте сохранённый `P-09_catalog_components.skp`.
2. Выделите один экземпляр в `ElectroPro_Root/Devices`, скопируйте и вставьте (Ctrl+C/Ctrl+V или Cmd+C/Cmd+V).
3. Выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-09_components/scan_duplicates.rb'
   ```
   Проверьте, что `manual_copy_paste_scan.json` показывает дубли UUID, если атрибуты копируются вместе с экземпляром.
4. Повторите Save As через меню SketchUp и проверьте, что связи Instance↔Definition и UUID сохраняются.
5. Проверьте, что после изменения определения через каталог существующие экземпляры не меняют свой `catalog_version_snapshot` без явной команды. Отдельно зафиксируйте, что общая `ComponentDefinition` визуально меняет геометрию всех ссылающихся экземпляров — это ограничение API, влияющее на политику версионирования определений.

## Критерии

- 1000 экземпляров из 5 определений, каждый с уникальным UUID; Definition не содержит проектных UUID;
- save/reopen и Save As сохраняют связи и UUID;
- обновление каталога не меняет snapshot-атрибуты без явной команды;
- `make_unique` и purge не ломают UUID и связи;
- вложенные трансформации дают корректные мировые координаты (≤ 0,01 мм).

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипты подготовлены, не выполнялись.
