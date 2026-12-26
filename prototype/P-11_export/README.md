# P-11 — XLSX/CSV Export Dependency Spike

## Цель

Проверить доступность CSV stdlib и оценить варианты XLSX (встроенная библиотека/gem, ручная генерация OOXML+ZIP, отказ от XLSX в пользу CSV) без самостоятельного принятия архитектурного решения.

## Запуск

1. Запустите SketchUp Pro 2024+ с **новой пустой моделью**.
2. В Ruby Console выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-11_export/run.rb'
   ```
3. Скрипт:
   - выполняет CSV export/import с RU/UK/Unicode, кавычками, переносами строк, запятыми и `; | & < >` (обычный UTF-8 и вариант с UTF-8 BOM);
   - проверяет доступность сторонних библиотек (`zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri`, `rexml/document`) без установки;
   - генерирует минимальный OOXML XLSX (`probe.xlsx`) вручную через stdlib `zlib` (ZIP + 2 листа);
   - проверяет структуру ZIP, CRC32, обязательные OOXML-части и XML-парсинг (если `rexml` доступен);
   - записывает `result.json` в `docs/validation/prototype_results/evidence/P-11_export/<timestamp>_<platform>/`.

## Обязательная ручная проверка XLSX

1. Скопируйте `probe.xlsx` с тестовой машины.
2. Откройте его в Microsoft Excel (Windows/macOS) и/или LibreOffice Calc (Windows/macOS).
3. Проверьте отсутствие предупреждений/ошибок открытия, наличие листов `Devices` и `Cables`, корректное отображение кириллицы и чисел.
4. Сделайте скриншот/зафиксируйте версию приложения в отчёте P-11.
5. Отдельно зафиксируйте лицензии, размер и совместимость с Ruby в SketchUp для любого стороннего gem, если он будет предложен архитектору.

## Важно

- Прототип не реализует production-экспорт с форматированием, итогами и группировками.
- Автоматическая проверка ZIP/XML **не** подтверждает совместимость с Excel/LibreOffice; это фиксируется как непроверенное до ручного открытия.
- Решение об использовании XLSX, чистом Ruby OOXML или CSV-only остаётся за архитектором.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипт подготовлен, не выполнялся.
