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
| Report status | `Verified` |

## 2. Objective

Проверить, какие Ruby-типы реально сохраняются в `AttributeDictionary` и переживают save/reopen, как обрабатываются Unicode/кириллица, `nil`, вложенные структуры и длинные строки (100 KB, 1 MB, 5 MB), а также замерить производительность chunked-записей для наборов 100 / 1 000 / 10 000 записей.

Связанные риски: **RISK-01**, **RISK-02**.

Гипотеза: `AttributeDictionary` позволяет надёжно хранить структурированные записи ElectroPro при chunking; практические лимиты и поведение типов известны.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ (Windows и macOS отдельно), встроенный Ruby, CEF, точные версии ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby в PATH отсутствует. Локально выполнена только проверка синтаксиса `ruby3.0 -c` (Ruby 3.0.2p107 из системных пакетов, не SketchUp Ruby). Встроенный Ruby SketchUp и его `AttributeDictionary` не проверялись.

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run3, `Windows_2027_run3`, 2026-12-26T21:20:43Z): 8/8 checks PASS.**

- Типы: `Integer` (42), `Float` (1234.567), `true`/`false`, ASCII/UTF-8 строки (в т.ч. `Кириллица / Українська / 日本語 / emoji: ✓`), пустая строка, пустой массив — round-trip после save/reopen PASS.
- **Наблюдаемое ограничение:** `AttributeDictionary` не сохраняет значения типа `Hash`: `empty_hash` и `nested_hash` после присваивания читаются как `nil` (записано в `type_errors`). `nil` также не сохраняется как ключ (`nil_probe` отсутствует после записи). Это не ошибка прототипа, а фактическое ограничение API; для production использовать JSON-строки/chunking.
- Длинные строки 100 KB, 1 MB, 5 MB: запись и round-trip после reopen PASS (5 MB записано за 0.0186 с, фактический размер 5 242 880 байт).
- Chunked JSON: 100 / 1 000 / 10 000 записей (chunk size 500) — 100% round-trip по checksum; сравнение chunk size 100 vs 1 000 на 1 000 записях — PASS.
- Save/reopen: SKP `747 071` байт, save `0.256` с, open `0.763` с; после reopen все наборы читаются.

## 7. Measurements

| Набор / операция | Запись, с | Чтение, с | Примечание |
|---|---:|---:|---|
| 100 записей, chunk 500 | 0.00095 | 0.00051 | 1 chunk |
| 1 000 записей, chunk 500 | 0.00772 | 0.00857 | 2 chunks |
| 10 000 записей, chunk 500 | 0.07689 | 0.04605 | 20 chunks, checksum совпал |
| 1 000 записей, chunk 100 | 0.01116 | 0.00416 | 10 chunks |
| 1 000 записей, chunk 1000 | 0.00637 | 0.00417 | 1 chunk |
| Large strings 100 KB / 1 MB / 5 MB | 0.00074 / 0.00415 / 0.01862 | — | round-trip после reopen PASS |
| Save / open SKP (747 071 байт) | 0.256 / 0.763 | — | open через версионный `open_file` |

## 8. Evidence

- `ElectroPro_Windows_2027_run3_evidence.zip` → `P-02_storage/20261226T212043Z_x64-mswin64_140/{result.json,P-02_storage_test.skp}`.
- `result.json`: 8/8 PASS, `type_errors` содержит только `empty_hash`, `nested_hash`, `nil_probe`; `measurements` содержит все замеры; `open` diagnostics подтверждает `open_result=0`.
- Также run2 (20261226T205222Z): 7/8 PASS; единственный FAIL был из-за старой проверки Hash, исправлен в run3.

## 9. Findings

- `AttributeDictionary` в SketchUp Pro 2027/Ruby 3.4.9 надёжно хранит JSON-строки chunked; 10 000 записей (20 chunks по 500) и строки до 5 MB сохраняются и читаются после reopen без потери данных.
- Hash-значения и `nil`-ключи не являются переносимыми через `AttributeDictionary`; production-формат должен хранить доменные структуры как JSON-строки (chunking), что уже предусмотрено архитектурой.
- Float 1234.567 и Unicode/кириллица пережили reopen точно.
- Формальные численные release-бюджеты не утверждались; замеры являются baseline для архитектора.

## 10. Status

**Verified (Windows 2027)** — все 8/8 автоматических проверок PASS; документированные ограничения Hash/nil не ломают выбранный JSON-string chunking. macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-01` и `RISK-02` для Windows 2027 подтверждены: chunked JSON-строки до 10 000 записей и 5 MB работают; Hash/nil не должны использоваться как прямой формат атрибутов. `storage_spec.md` не изменялся; правила формата сериализации и budgets остаются на утверждение архитектора (OPEN-06).

## 12. Recommendation

1. Для production закрепить хранение структур только как JSON-строк с chunking и явной валидацией размера/типа; Hash/nil не сохранять.
2. Повторить P-02 на macOS и сравнить save/open/read метрики.
3. Утвердить численные thresholds/budgets по P-02/P-05/P-10 (OPEN-06).
