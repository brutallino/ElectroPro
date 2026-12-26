# P-02 — AttributeDictionary & Storage

## Цель

Проверить типы, Unicode/кириллицу, вложенные значения, длинные строки, точность Float, save/reopen, лимиты и производительность `AttributeDictionary` на наборах 100 / 1 000 / 10 000 записей.

## Запуск

1. Запустите SketchUp Pro 2024+ с новой пустой моделью.
2. В Ruby Console выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-02_storage/run.rb'
   ```
3. Скрипт:
   - создаст тестовые словари;
   - запишет типы, Unicode, вложенные структуры, длинные строки 100 KB / 1 MB / 5 MB;
   - запишет наборы 100 / 1 000 / 10 000 JSON-записей (chunk size 500);
   - дополнительно сравнит chunk size 100 и 1 000 на 1 000 записях;
   - сохранит новый временный SKP в каталоге evidence;
   - откроет его через `Sketchup.open_file` и проверит round-trip;
   - запишет `result.json` в `docs/validation/prototype_results/evidence/P-02_storage/<timestamp>_<platform>/`.
4. Повторите отдельно на Windows и macOS.

## Что фиксируется

- время записи/чтения каждого набора;
- размер SKP;
- время save и open;
- ошибки типов/`nil`/вложенных структур;
- побайтовый/поконтентный round-trip Unicode и длинных строк;
- фактическое поведение Float;
- ограничения и рекомендации по chunk/manifest index.

## Критерии

- Все данные корректно восстанавливаются после save/reopen.
- Unicode и кириллица не теряются.
- Незадекларированная потеря точности Float не обнаружена.
- Практические ограничения AttributeDictionary задокументированы.
- Подготовлена рекомендация по chunk size и manifest/index.

10 000 записей — это тестовая точка, а не универсальный предел.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипт подготовлен, не выполнялся.
