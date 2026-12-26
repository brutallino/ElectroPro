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
| Report status | `Blocked` |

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

Реальный запуск в SketchUp **не выполнялся**. Ни одна метрика производительности, размера файла или стабильности повторов не получена.

Локальная проверка: `ruby3.0 -c prototype/P-10_performance/run.rb` — синтаксис OK. Это не является измерением производительности SketchUp.

## 7. Measurements

Таблица измерений пуста: фактические секунды, байты SKP/JSON, process usage и variation_percent отсутствуют. В `result.json` при реальном запуске будет явно указано `numeric_budgets: null` и необходимость утверждения бюджета архитектором.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-10_performance/run.rb`;
- `prototype/P-10_performance/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-10_performance/<timestamp>_<platform>/result.json`;
- `<dataset>_r<N>.skp`, `<dataset>_r<N>_export.json`;
- скриншоты/log Ruby Console при ошибках; отдельные прогоны Windows и macOS.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Сценарий охватывает требуемые датасеты и повторы, не устанавливая численные бюджеты самостоятельно.
- Остаются непроверенными реальная скорость build/rebuild 15 000 сегментов, поведение больших JSON/атрибутов, размер SKP и стабильность повторов.
- Очистка модели между датасетами и `purge_unused` требуют проверки на реальном API; код предусматривает сброс рабочей модели, но фактическое поведение неизвестно.

## 10. Status

**Blocked** — скрипт подготовлен, но реальный запуск в SketchUp Pro 2024+ Windows/macOS недоступен.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-19**, **RISK-13**, **RISK-09**, **RISK-01** остаются **Unverified**; **OPEN-06** (численные бюджеты/chunking thresholds) остаётся открытым. Без фактических замеров на обеих платформах менять `testing.md`/`storage_spec.md` нельзя.

## 12. Recommendation

1. Запустить `run.rb` без фильтра в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Зафиксировать версии SketchUp/Ruby/ОС/CPU/CEF, `result.json`, файлы SKP/JSON и, при аномалиях, скриншоты/логи.
3. При необходимости повторить замеры больше 2 раз для оценки стабильности; не скрывать выбросы.
4. Передать архитектору фактические метрики для утверждения численных release-бюджетов и стратегии chunking/index.
