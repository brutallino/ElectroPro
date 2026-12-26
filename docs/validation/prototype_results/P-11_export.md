# P-11 — XLSX/CSV Export Dependency Spike

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-11 |
| Area | CSV stdlib round-trip, dependency probe, minimal OOXML+ZIP XLSX probe, export decision support |
| Scripts | `prototype/P-11_export/run.rb` |
| Instructions | `prototype/P-11_export/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить доступность CSV stdlib в целевом Ruby SketchUp и выполнить CSV export/import round-trip с RU/UK/Unicode, кавычками, переносами строк и спецсимволами. Для XLSX (обязателен по Q-23) собрать decision support: доступность сторонних библиотек в runtime SketchUp, проверяемая возможность генерации минимального OOXML+ZIP на stdlib `zlib`, а также ограничения и варианты для архитектора. Прототип не принимает архитектурное решение за архитектора и не реализует production-экспорт.

Связанные риски: **RISK-18**, **RISK-01 (частично)**.

Гипотеза: CSV работает на stdlib; для XLSX либо существует приемлемый вариант без внешней зависимости (pure-Ruby OOXML+ZIP), либо требуется явное решение архитектора о зависимости/подходе.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно, встроенный Ruby SketchUp; дополнительно Microsoft Excel и/или LibreOffice Calc для проверки открытия `probe.xlsx`.

Фактическая среда:
- целевой SketchUp Pro 2024+ Windows/macOS и Microsoft Excel отсутствуют;
- локально установлен Ruby 3.2.9 (`2025-07-24 revision 8f611e0c46`, Linux x86_64) с REXML 3.3.9, CSV 3.2.6, JSON 2.6.3, Zlib 3.0.0; это **не** встроенный Ruby SketchUp;
- также доступен Python 3.10.12 и LibreOffice 7.3.7.2 (Linux, headless);
- локальный preflight не заменяет проверку на Windows/macOS, в SketchUp Ruby и в Microsoft Excel.

## 4. Test Cases

1. Probe доступности stdlib `csv`, `zlib`, `json` и сторонних библиотек `zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri`, `rexml/document` (только `require`, без установки).
2. CSV export/import round-trip с RU/UK/EN, Unicode, кавычками, запятыми, переносами строк и спецсимволами `; | & < >`.
3. CSV с UTF-8 BOM (`EF BB BF`) и проверка round-trip чтением с BOM.
4. Генерация минимального OOXML XLSX (`probe.xlsx`, 2 листа: Devices/Cables) вручную через stdlib `zlib`: ZIP local/central headers, EOCD, raw deflate, CRC32.
5. Проверка ZIP magic `PK`, структуры/ZIP entries, CRC32, обязательных OOXML-частей (`[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/styles.xml`, `xl/worksheets/sheet1.xml`, `sheet2.xml`).
6. XML-парсинг сгенерированных частей, если доступен `rexml` (или фиксация его отсутствия).
7. Обязательная ручная проверка открытия `probe.xlsx` в Excel/LibreOffice Calc на Windows/macOS (кириллица, числа, листы, предупреждения).

## 5. Expected Results

- CSV export/import работает на stdlib с RU/UK/Unicode и спецсимволами, включая BOM-вариант;
- в `result.json` зафиксирована фактическая доступность/недоступность библиотек в SketchUp Ruby на обеих ОС;
- минимальный OOXML+ZIP генерируется и проходит структурную/CRC/XML-проверку;
- если XLSX нельзя реализовать без новой зависимости, это явно вынесено архитектору (не решается прототипом);
- полная совместимость Excel/LibreOffice подтверждается только ручной проверкой и скриншотами.

## 6. Actual Results

**Целевой запуск в SketchUp Pro 2024+ (Windows/macOS) не выполнялся.** Runtime SketchUp Ruby, Microsoft Excel и целевые Windows/macOS не проверялись; ответ о доступности библиотек в SketchUp Ruby отсутствует.

Локальный pure-Ruby preflight (Ruby 3.2.9, Linux, **не** SketchUp и **не** целевые ОС):
- CSV round-trip обычный и с BOM: **PASS** (4 строки, 6 колонок, обычный файл 431 байт, BOM-файл 434 байта, BOM присутствует, RU/UK/Unicode и спецсимволы сохранены);
- генерация minimal XLSX: **PASS** (`probe.xlsx` 2 814 байт, 7 entries);
- собственная проверка ZIP (`verify_zip`): `valid=true`, `crc_ok=true`, содержимое всех 7 entries совпало;
- независимая проверка Python `zipfile`: `testzip()` вернул `None` (без ошибок), все 7 имён entries корректны;
- REXML-ветка (Ruby 3.2.9, REXML 3.3.9): `available=true`, `ok=true`, все 7 XML-частей разобраны без ошибок;
- независимая проверка Python `ElementTree`: все 7 XML-частей разобраны без ошибок;
- LibreOffice 7.3.7.2 (Linux, headless) открыл `probe.xlsx` без ошибки формата (exit=0): HTML-экспорт содержит оба листа `Devices`/`Cables`, `DEV-001`, `CBL-001`, кириллицу RU/UK; CSV-экспорт с явным UTF-8 фильтром содержит корректную кириллицу. При экспорте в CSV с фильтром по умолчанию кириллица вышла как `?` из-за кодировки экспорта LibreOffice, а не из-за ZIP/XML — это отдельное ограничение CLI-фильтра.

Важно: локальный preflight подтверждает лишь исправность алгоритма на Ruby 3.2.9/Linux и открытие minimal XLSX в Linux LibreOffice; он не подтверждает работу в SketchUp Ruby, целевых Windows/macOS или Microsoft Excel, а тем более полную production-совместимость.

Локальная статическая проверка: `ruby -c prototype/P-11_export/run.rb` (Ruby 3.2.9) — синтаксис OK. В ходе preflight исправлены: сравнение CSV после парсинга (строковые значения), raw deflate (`-Zlib::MAX_WBITS`) для ZIP и CSV expected rows.

## 7. Measurements

Целевые измерения SketchUp/Windows/macOS отсутствуют.

Локальный preflight (не target, приведён только как техническая проверка алгоритма):
- Ruby 3.2.9 (Linux x86_64): CSV-файл 431 байт, BOM-файл 434 байта, 4 строки;
- minimal XLSX: 2 814 байт, 7 ZIP entries, ZIP CRC/структура/XML OK (проверено Ruby `verify_zip`, REXML 3.3.9, Python `zipfile`/`ElementTree`);
- LibreOffice 7.3.7.2 headless: открытие `probe.xlsx` — exit=0; HTML/CSV (UTF-8) экспорт содержит оба листа и кириллицу.

Численные performance-бюджеты не устанавливаются.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-11_export/run.rb`;
- `prototype/P-11_export/README.md`.

Локальный preflight выполнялся во временном каталоге вне репозитория (`/tmp/opencode/preflight_ruby_out/`); в репозиторий артефакты не добавлялись.

Планируемые evidence при реальном запуске:
- `docs/validation/prototype_results/evidence/P-11_export/<timestamp>_<platform>/result.json`;
- `export_probe.csv`, `export_probe_bom.csv`, `probe.xlsx`;
- скриншоты открытия `probe.xlsx` в Excel/LibreOffice Calc и фиксация версий приложений;
- отдельные наборы Windows/macOS.

## 9. Findings

- Локальный preflight на Ruby 3.2.9 показал, что pure-Ruby генерация минимального OOXML+ZIP на stdlib `zlib` технически возможна и проходит структурную/CRC/XML-проверку, включая нативную REXML-ветку; это не решает вопрос production-объёма (форматирование, итоги, группировки, shared strings, стили, совместимость Excel/LibreOffice).
- Minimal `probe.xlsx` успешно открыт LibreOffice 7.3.7.2 (Linux, headless) с экспортом обоих листов и кириллицы, но Microsoft Excel и целевые Windows/macOS ещё не проверены; полная совместимость — **не подтверждена**.
- Доступность `rexml`, `csv`, `zlib` и сторонних gem в реальном SketchUp Ruby остаётся неизвестной; это ключевой результат P-11 на целевых ОС.
- В локальном окружении Ruby 3.2.9 — отдельная установка вне SketchUp; она не доказывает наличие тех же версий и gem в SketchUp Pro 2024+/2027.
- Решение об обязательном XLSX-подходе (pure-Ruby OOXML, одобренная зависимость или иной вариант) остаётся за архитектором; Q-23 не пересматривается прототипом.

## 10. Status

**Blocked** — целевой запуск в SketchUp Pro 2024+ Windows/macOS и ручная проверка Excel/LibreOffice недоступны; локальный pure-Ruby preflight пройден, но не считается подтверждением целевой среды.

## 11. Architecture Impact

Подтверждённых изменений архитектуры нет. **RISK-18** остаётся **Unverified** для целевой среды. Требование Q-23 (CSV и multi-sheet XLSX) не отменяется; при отсутствии приемлемого варианта прототип передаёт архитектору варианты и ограничения для явного решения.

## 12. Recommendation

1. Запустить `run.rb` в SketchUp Pro 2024+ отдельно на Windows и macOS; сохранить `result.json` и файлы CSV/XLSX.
2. Открыть `probe.xlsx` в Microsoft Excel и LibreOffice Calc на целевых ОС, зафиксировать предупреждения/корректность листов и кириллицы скриншотами.
3. Зафиксировать версии Ruby/gem, наличие/отсутствие `rexml`, `zlib`, `csv` и сторонних библиотек в SketchUp Ruby.
4. Передать архитектору сравнительный отчёт по подходам XLSX с оценкой объёма pure-Ruby реализации или зависимости (лицензия, размер, совместимость Ruby).
