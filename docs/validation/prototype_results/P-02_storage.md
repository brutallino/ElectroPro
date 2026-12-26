# P-02 — AttributeDictionary Capacity, Types & Performance

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-02 |
| Area | AttributeDictionary, types, Unicode, long strings, chunking, save/reopen |
| Scripts | `prototype/P-02_storage/run.rb` |
| Instructions | `prototype/P-02_storage/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить, какие Ruby-типы реально сохраняются в `AttributeDictionary` и переживают save/reopen, как обрабатываются Unicode/кириллица, `nil`, вложенные структуры и длинные строки (100 KB, 1 MB, 5 MB), а также замерить производительность chunked-записей для наборов 100 / 1 000 / 10 000 записей.

Связанные риски: **RISK-01**, **RISK-02**.

Гипотеза: `AttributeDictionary` позволяет надёжно хранить структурированные записи ElectroPro при chunking; практические лимиты и поведение типов известны.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ (Windows и macOS отдельно), встроенный Ruby, CEF, точные версии ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby в PATH отсутствует. Локально выполнена только проверка синтаксиса `ruby3.0 -c` (Ruby 3.0.2p107 из системных пакетов, не SketchUp Ruby). Встроенный Ruby SketchUp и его `AttributeDictionary` не проверялись.

## 4. Test Cases

1. Запись/чтение типов: `Integer`, `Float` (1234.567), `true`/`false`, ASCII/UTF-8 строки, пустые строка/массив/hash, вложенный hash с массивом и вложенным hash, `nil`.
2. Unicode/кириллица RU/UK/Japanese/emoji в значениях.
3. Длинные строки 100 KB, 1 MB, 5 MB: запись, save/reopen, сравнение содержимого.
4. Chunked JSON-наборы 100 / 1 000 / 10 000 записей с chunk size 500: запись, save/reopen, чтение, checksum.
5. Сравнение chunk size 100 и 1 000 на 1 000 записей.
6. Замер времени записи/чтения, save/open и размера SKP.
7. Проверка, что SKP остаётся открываемым после каждого набора; фиксация ошибок типов/лимитов.

## 5. Expected Results

- 100% тестовых значений корректно читаются после reopen без потерь и искажений, включая Unicode и Float (или фиксируется точное наблюдаемое поведение);
- длинные строки и chunked-наборы проходят round-trip по содержимому/checksum;
- при превышении лимита ошибка фиксируется, модель не повреждается;
- 10 000 записей — тестовая точка, а не объявленный универсальный предел;
- подготовлены фактические временные метрики и рекомендация по chunk size/index.

## 6. Actual Results

Реальный запуск в SketchUp **не выполнялся** (нет SketchUp Pro 2024+ Windows/macOS). Ни один тип, лимит, Unicode-кейс или chunk-замер не проверен на `AttributeDictionary`.

Локальная проверка: `ruby3.0 -c prototype/P-02_storage/run.rb` — синтаксис OK. Это не подтверждает доступность Ruby-классов SketchUp и не является измерением API.

## 7. Measurements

Метрики AttributeDictionary (запись/чтение, save/open, размер SKP, ошибки/лимиты) **не получены**. Численные пороги не устанавливаются.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-02_storage/run.rb`;
- `prototype/P-02_storage/README.md`.

Планируемые evidence при реальном запуске:
- `docs/validation/prototype_results/evidence/P-02_storage/<timestamp>_<platform>/P-02_storage_test.skp`;
- `.../result.json` с `measurements`, `type_errors`, `notes` и checks.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Скрипт покрывает требуемые типы, длинные строки и chunking, включая отдельное сравнение chunk 100 vs 1000.
- Поведение `nil`, вложенных массивов/hash и Float в `AttributeDictionary` является ключевым непроверенным фактом; статический код не может его подтвердить.
- Нет оснований считать 10 000 записей пределом или утверждать, что chunk size 500 оптимален.

## 10. Status

**Blocked** — подготовлен и синтаксически проверен скрипт, но реальный запуск в SketchUp Pro 2024+ Windows/macOS невозможен в текущей среде.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-01** и **RISK-02** остаются **Unverified**. Требования `storage_spec.md` не меняются до фактических результатов; если реальные лимиты будут ниже ожидаемых, потребуется fallback по chunking/serialization с согласованием архитектора.

## 12. Recommendation

1. Запустить `prototype/P-02_storage/run.rb` в новой пустой модели SketchUp Pro 2024+ на Windows и macOS.
2. Сохранить `result.json`, тестовый SKP, версии SketchUp/Ruby/ОС и, при необходимости, скриншоты Ruby Console.
3. Зафиксировать точные наблюдаемые лимиты/ошибки без подгонки под гипотезу.
4. После получения метрик обеих платформ согласовать с архитектором chunking/index и численные пороги.
