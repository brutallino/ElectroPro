# P-10 — Performance Baseline / Synthetic Projects

## Цель

Получить воспроизводимые метрики на трёх синтетических датасетах: малый дом (100 устройств / 300 сегментов), большой дом (1 000 / 3 000), небольшой коммерческий объект (5 000 / 15 000). Замерить build/rebuild геометрии, AttributeDictionary write/read, JSON generate/parse/write/read, save/open SKP, базовую валидацию, размер файлов и разброс между повторами.

## Запуск

1. Запустите SketchUp Pro 2024+ с **новой пустой моделью**.
2. В Ruby Console выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-10_performance/run.rb'
   ```
3. По умолчанию выполняются все три датасета, 2 повтора (`ELECTROPRO_P10_REPEATS`, по умолчанию `2`). Для отладочного прогона можно ограничить список:
   ```ruby
   ENV['ELECTROPRO_P10_DATASETS'] = 'small_house'
   load '/absolute/path/to/ElectroPro/prototype/P-10_performance/run.rb'
   ```
   Полный прогон для отчёта выполняется без фильтра.
4. Скрипт работает только в новой временной модели, создаёт отдельные SKP/JSON в `docs/validation/prototype_results/evidence/P-10_performance/<timestamp>_<platform>/`, между датасетами очищает тестовую модель.
5. Повторите отдельно на Windows и macOS; зафиксируйте версии SketchUp/Ruby/CEF/ОС/CPU и сделайте скриншоты/логи.

## Что фиксируется

- время создания и rebuild геометрии;
- время записи/чтения chunked AttributeDictionary (chunk size 500);
- JSON generate/parse/write/read и SHA-256;
- save/open SKP, размеры SKP и JSON;
- базовая валидация: количество, уникальность UUID, отсутствие потерь;
- разброс времени между повторами в процентах;
- process usage / memory snapshot (если доступно Ruby API).

## Критерии

- метрики воспроизводимы на Windows и macOS, различия платформ фиксируются;
- ни один сценарий не приводит к падению/повреждению файла;
- данные проходят round-trip проверки после каждого reopen;
- численные release-бюджеты **не устанавливаются прототипом** и требуют утверждения архитектора после фактических замеров.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипт подготовлен, не выполнялся.
