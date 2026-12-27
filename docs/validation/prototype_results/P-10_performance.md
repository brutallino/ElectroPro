# P-10 — Performance Baseline / Synthetic Projects

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-10 |
| Area | Synthetic datasets (100/300, 1000/3000, 5000/15000), geometry build/rebuild, AttributeDictionary chunking, JSON export/import, save/open SKP, validation, repeatability |
| Scripts | `prototype/P-10_performance/run.rb` |
| Instructions | `prototype/P-10_performance/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Verified` |

## 2. Objective

Получить воспроизводимые метрики на трёх синтетических датасетах:
- `small_house`: 100 устройств / 300 сегментов;
- `large_house`: 1 000 / 3 000;
- `small_commercial`: 5 000 / 15 000.

Замерить build и rebuild геометрии, chunked `AttributeDictionary` (chunk size 500) write/read, JSON generate/parse/write/read и SHA-256, save/open SKP, базовую валидацию (количество, UUID, потери/дубли), размеры SKP/JSON, process usage и разброс между повторами.

Связанные риски: **RISK-19**, **RISK-13**, **RISK-09**, **RISK-01**.

Гипотеза: целевые объёмы достижимы за приемлемое время; известны узкие места; численные release-бюджеты могут быть предложены архитектору после фактических измерений на Windows и macOS.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; одинаковые/фиксируемые характеристики CPU, RAM, ОС, версии SketchUp/Ruby/CEF. Результаты Windows и macOS не взаимозаменяемы.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально проверен только синтаксис `prototype/P-10_performance/run.rb` через Ruby 3.0.2p107 (не SketchUp Ruby).

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

## 4. Test Cases

1. Для каждого датасета: build `ElectroPro_Root` с `Devices` (100/1000/5000 компонентов) и `Cable_Routes` (300/3000/15000 сегментов).
2. Проверка соответствия количества устройств и сегментов датасету.
3. Rebuild маршрутной геометрии (полная перестройка) с замером времени.
4. JSON generate и SHA-256 для всех записей датасета.
5. Запись chunked `AttributeDictionary` (chunk size 500) и фиксация времени/размера словаря.
6. Повторы (по умолчанию 2, `ELECTROPRO_P10_REPEATS`):
   - save SKP;
   - reopen SKP;
   - валидация количества и UUID;
   - чтение/парсинг AttributeDictionary и сверка hash;
   - JSON export/import (generate/write/read/parse) и сверка hash.
7. Расчёт вариации времени между повторами (%).
8. Фиксация process usage, если доступно Ruby API.
9. Запуск без фильтра `ELECTROPRO_P10_DATASETS` для полного отчёта; отдельно на Windows и macOS.

## 5. Expected Results

- Для каждого датасета получены воспроизводимые метрики на Windows и macOS;
- ни один сценарий не приводит к падению или повреждению файла;
- данные проходят round-trip проверки (количество, UUID, hash) после каждого reopen;
- вариация между повторами зафиксирована (ориентир Phase 0.5 ±20%, но бюджет не устанавливается прототипом);
- выявлены операции, требующие chunking/индексации, и fallback;
- численные release-бюджеты **не утверждаются** прототипом, а предлагаются архитектору.

## 6. Actual Results

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T21:04:21Z): 27/27 checks PASS.**

Все три датасета и 2 повтора выполнены без падений и повреждений файлов; после каждого reopen пройдены проверки количества, UUID (0 missing/duplicate), AttributeDictionary round-trip hash и JSON export/import hash.

- `small_house` (100 devices / 300 segments): build 0.0176 с (403 entities), route rebuild 0.0109 с, JSON 215 531 байт; SKP ~360–361 KB.
- `large_house` (1000 / 3000): build 0.353 с (4003 entities), rebuild 0.296 с, JSON 2 171 513 байт; SKP ~412 KB.
- `small_commercial` (5000 / 15000): build 6.280 с (20 003 entities), rebuild 5.785 с, JSON 11 021 495 байт; SKP ~1 258 KB.
- Save/open SKP: small_house save ~0.164–0.173 с / open ~0.748–0.725 с; large_house 0.178–0.185 / 0.744–0.729 с; small_commercial 0.320–0.335 / 0.972–1.034 с.
- JSON export/import: generate/parse <0.1 с на малых/средних, small_commercial export generate 0.034–0.042 с, import parse 0.051–0.105 с.
- AttributeDictionary: запись 20 000 records (40 chunks) 0.1095 с; read/parse small_commercial ~0.156–0.205 с после reopen.
- Валидация после reopen: 400/4000/20000 expected, 0 missing UUID, 0 duplicate UUID, observed unique = expected.
- Release budgets: `numeric_budgets: null`, `proposal_required_from_architect: true`; прототип бюджеты не устанавливает.

## 7. Measurements

| Dataset | Build, с | Rebuild route, с | Entities | SKP, байт | Save, с (r1/r2) | Open, с (r1/r2) | Attr read, с (r1/r2) | JSON bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| small_house (100/300) | 0.018 | 0.011 | 403 | 359 852 / 361 095 | 0.164 / 0.173 | 0.748 / 0.725 | 0.0027 / 0.0025 | 215 531 |
| large_house (1000/3000) | 0.353 | 0.296 | 4 003 | 412 322 / 412 323 | 0.178 / 0.185 | 0.744 / 0.729 | 0.0246 / 0.0325 | 2 171 513 |
| small_commercial (5000/15000) | 6.280 | 5.785 | 20 003 | 1 258 299 / 1 258 297 | 0.335 / 0.320 | 1.034 / 0.972 | 0.2048 / 0.1557 | 11 021 495 |

Разброс между повторами (variation_percent): save 3.7–5.4%, open 2.0–6.2%, JSON generate/parse 0.3–69.5% (максимум на small_commercial JSON import parse из-за GC/единичного выброса; выброс не скрыт). Process usage: `Process.times` user 40.39–58.25 с, system 27.14–27.84 с; max RSS недоступен через Ruby runtime.

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip` → `P-10_performance/20261226T210421Z_x64-mswin64_140/`:
  - `result.json` (27/27 PASS, dataset_results, variation_percent, process_usage, budgets);
  - `small_house_r{1,2}.skp` + `_export.json`, `large_house_r{1,2}.skp` + `_export.json`, `small_commercial_r{1,2}.skp` + `_export.json`.
- Лог `Windows_2027_run2.txt` (завершение `P-10 performance results written ...`).

## 9. Findings

- На Windows 2027 все три синтетических датасета строятся, сохраняются, повторно открываются и проходят round-trip валидацию; коррупции файлов не обнаружено.
- Основные затраты: `small_commercial` build 6.28 с и route rebuild 5.79 с; SQLite/JSON/AttributeDictionary операции остаются <0.21 с, save/open SKP <1.1 с. Узкие места — создание/перестройка 20 000 entities и импорт-парсинг 11 MB JSON (единичный выброс variation).
- `AttributeDictionary` chunking 500 записей выдерживает 20 000 записей (40 chunks) с быстрым чтением (~0.16–0.20 с).
- Process.times доступен, но max RSS не отдаётся; для production-бюджетов памяти нужен внешний сбор памяти/другой способ (вне Ruby Process.times).
- Численные release-бюджеты не утверждены (OPEN-06); variation >20% на одном JSON-замере (`small_commercial` import parse 69.5%) требует повторных замеров/анализа GC перед фиксацией бюджета.
- macOS не проверялась.

## 10. Status

**Verified (Windows 2027)** — 27/27 PASS, метрики получены для всех датасетов; release-бюджеты остаются открытым решением архитектора (OPEN-06). macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-19`, `RISK-13`, `RISK-09`, `RISK-01` получили Windows baseline; численные пороги/budgets должны утверждаться архитектором на основании этих метрик и замеров macOS. `testing.md`/`storage_spec.md` не изменялись; `OPEN-06` остаётся открытым.

## 12. Recommendation

1. Утвердить архитектурой численные release-бюджеты по Windows baseline и повторить замеры на macOS.
2. Повторить `small_commercial` с большим числом повторов/после GC-стабилизации для проверки выброса JSON import parse.
3. Для памяти добавить внешний мониторинг процесса (Ruby max RSS не доступен).
