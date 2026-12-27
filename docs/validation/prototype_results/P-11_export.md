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
| Report status | `Partially Verified` |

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

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T21:04:58Z): 3/3 checks PASS.**

- Dependency probe в SketchUp Ruby 3.4.9/Windows 2027: `csv`, `zlib`, `json`, `rexml/document` — **available**; сторонние `zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri` — **unavailable** (`LoadError`).
- CSV export/import: 4 строки, 6 колонок; обычный файл 436 байт, BOM-вариант 439 байт; RU/UK/Unicode и спецсимволы `; | & < >` round-trip PASS; generate 0.000175 с, write 0.000370 с, read 0.00385 с, parse 0.000307 с.
- Minimal XLSX: `probe.xlsx` 2 814 байт, 7 ZIP entries (Devices/Cables), structural/ZIP/CRC/XML verification PASS; write 0.00097 с, verify 0.0052 с; использует stdlib `zlib` (сторонние XLSX gem отсутствуют).
- **Не подтверждено:** открытие `probe.xlsx` в Microsoft Excel/LibreOffice Calc на Windows/macOS и скриншоты; `excel_compatibility_verified=false`. Автоматическая ZIP/XML-проверка не заменяет офисное приложение.
- Локальный Linux preflight (Ruby 3.2.9/LibreOffice 7.3.7.2 headless) остаётся дополнительным подтверждением алгоритма, не целевой Windows/Excel.

## 7. Measurements

- CSV: bytes 436 / BOM 439; generate 0.000175 с; write 0.000370 с; read 0.00385 с; parse 0.000307 с.
- XLSX: 2 814 байт, 7 entries; write 0.00097 с; verify 0.0052 с.
- Dependency probe: stdlib csv/zlib/json/rexml true; zip/rubyzip/write_xlsx/caxlsx/axlsx/nokogiri false.
- Локальный preflight Linux: minimal XLSX открыт LibreOffice headless export=HTML/CSV с листами Devices/Cables и кириллицей (не Windows/Excel).

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip` → `P-11_export/20261226T210458Z_x64-mswin64_140/{result.json,export_probe.csv,export_probe_bom.csv,probe.xlsx}` (3/3 PASS).
- `result.json` содержит `dependency_probe`, `stdlib`, `minimal_xlsx_entries`, `excel_compatibility_verified=false`.
- Скриншоты Excel/LibreOffice отсутствуют.

## 9. Findings

- В SketchUp Pro 2027 на Windows доступны только stdlib `csv`, `zlib`, `json`, `rexml/document`; сторонних ZIP/XLSX gem нет. Pure-Ruby генерация минимального OOXML+ZIP на `zlib` работает в SketchUp Ruby: `probe.xlsx` структурно валиден (7 entries, CRC/XML).
- CSV на stdlib работает с RU/UK/Unicode, BOM и спецсимволами; скорость высокая.
- Для production multi-sheet XLSX с форматированием/итогами/группировками pure-Ruby OOXML потребует значительного объёма реализации; внешних gem нет. Решение (pure-Ruby OOXML vs одобренная зависимость vs пересмотр формата) остаётся архитектору; Q-23 не изменено.
- Совместимость `probe.xlsx` с Microsoft Excel/LibreOffice Calc на Windows не проверена; поэтому `Partially Verified`.

## 10. Status

**Partially Verified (Windows 2027)** — 3/3 автоматических проверки PASS; ручное открытие XLSX в Excel/LibreOffice Calc на Windows/macOS не подтверждено; macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-18`/часть `RISK-01` подтверждены для Windows 2027: stdlib состав известен, pure-Ruby minimal XLSX технически возможен; production-объём XLSX и решение по зависимости — открытый вопрос архитектору. Q-23 не пересматривалось.

## 12. Recommendation

1. Открыть `probe.xlsx` из run2 в Microsoft Excel (Windows) и LibreOffice Calc (Windows/macOS), проверить листы `Devices`/`Cables`, кириллицу/числа и приложить скриншоты.
2. Вынести архитектору оценку pure-Ruby OOXML (форматирование, итоги, группировки, shared strings) vs зависимости.
3. Повторить dependency probe на macOS.
