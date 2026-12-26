# P-08 — HtmlDialog Bridge: Payload, Lifecycle & Concurrency

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-08 |
| Area | `UI::HtmlDialog`, `add_action_callback`, `execute_script`, allowlist, envelopes, payload sizes, concurrency, timeout, progress, close/reopen lifecycle |
| Scripts | `prototype/P-08_bridge/run.rb`, `prototype/P-08_bridge/bridge_test.html` |
| Instructions | `prototype/P-08_bridge/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить фактический механизм Ruby ↔ JavaScript bridge на `UI::HtmlDialog` в SketchUp Pro 2024+ (Windows/macOS): допустимые размеры payload (1 KB / 100 KB / 1 MB / 10 MB) в обе стороны, Unicode RU/UK/EN/спецсимволы, allowlist методов и structured errors/envelopes, idempotency replay по `request_id`, 100 последовательных запросов, 10 in-flight, timeout и поздний ответ, progress через `UI.start_timer` и из блокирующего callback, закрытие/повторное открытие диалога без падения.

Связанные риски: **RISK-14**, **RISK-15**, **RISK-20 (частично)**.

Гипотеза: выбранный механизм bridge выдерживает требуемые payload, Unicode, несколько запросов и корректно переживает закрытие/повторное открытие диалога; ограничения главного потока/таймаутов фиксируются фактически.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; встроенный Ruby, CEF/HtmlDialog, точные версии ОС/CPU/CEF.

Фактическая среда: Linux x86_64 без SketchUp Pro и без CEF-диалога SketchUp. Локально:
- `ruby3.0 -c prototype/P-08_bridge/run.rb` — синтаксис OK (Ruby 3.0.2p107, не SketchUp Ruby);
- `node --check` для `<script>` из `bridge_test.html` — синтаксис OK (Node v18.20.8).

## 4. Test Cases

1. Открытие `HtmlDialog` и загрузка `bridge_test.html`; проверка доступности callback allowlist.
2. Payload 1 KB, 100 KB, 1 MB, 10 MB в обе стороны; фиксация успешных/неуспешных размеров, точных ошибок/таймаутов и времени round-trip.
3. Unicode RU/UK/EN и спецсимволы JSON ↔ JS без искажений.
4. 100 последовательных запросов: совпадение `request_id`, порядок ответов.
5. 10 in-flight запросов с разными задержками: корректные ответы, отсутствие зависаний.
6. Повтор `request_id` (idempotency replay): повторно не выполняется.
7. Timeout на JS и поздний ответ Ruby: проверка, что Ruby operation не отменяется, и фиксация поведения.
8. Progress через `UI.start_timer` (~2 с): задержки доставки событий.
9. Progress из блокирующего Ruby callback (~2 с): фиксация блокировки UI/невозможности обновления.
10. Закрытие диалога, попытка dispatch в закрытый диалог, повторное открытие и продолжение работы.
11. Запись `bridge.log`, `js_report_initial.json`, `js_report_reopened.json`, `result.json`; ручной скриншот диалога.

## 5. Expected Results

- Payload минимум 100 KB, целевой 1 MB проходит без обрезки/искажений в обе стороны; 10 MB — фактический результат фиксируется даже при ошибке;
- RU/UK/EN и спецсимволы round-trip без потерь;
- 100 последовательных запросов получают ответы с совпадающим `request_id` и в порядке очереди;
- 10 in-flight запросов завершаются корректно, без зависаний;
- duplicate `request_id` не выполняет операцию повторно;
- закрытие диалога во время запроса не роняет SketchUp/Ruby; повторное открытие работает;
- timeout не отменяет начатую Ruby-операцию; поведение задокументировано;
- progress при таймере/блокирующем callback измерен и зафиксирован.

## 6. Actual Results

Реальный запуск в SketchUp **не выполнялся**. CEF/HtmlDialog, payload-лимиты, concurrency, timeout, progress и close/reopen не проверены.

Локально подтверждён только синтаксис Ruby и JS. Синтаксическая корректность не доказывает работоспособность bridge в CEF/SketchUp.

## 7. Measurements

Время round-trip, максимальный прошедший payload, `max_event_gap_ms`, `first_event_delay_ms`, поведение 100/10/in-flight и timeout **не получены**.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-08_bridge/run.rb`;
- `prototype/P-08_bridge/bridge_test.html`;
- `prototype/P-08_bridge/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-08_bridge/<timestamp>_<platform>/bridge.log`;
- `.../js_report_initial.json`;
- `.../js_report_reopened.json`;
- `.../result.json`;
- скриншот диалога и, при необходимости, CEF console/Ruby Console.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- JS-сьют включает все требуемые сценарии, включая фиксацию неуспеха 10 MB как результата, а не сокрытие ошибки.
- Главный непроверенный риск — фактическое поведение CEF/SketchUp при больших payload, закрытии диалога и блокирующем callback; статическая проверка этого не подтверждает.
- Ограничение progress при блокирующем Ruby callback ожидается как архитектурная проблема, но требует фактического измерения до проектных выводов.

## 10. Status

**Blocked** — скрипты подготовлены и синтаксически проверены локально, но реальный запуск в SketchUp Pro 2024+ Windows/macOS и CEF недоступен.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-14**, **RISK-15** и часть **RISK-20** остаются **Unverified**; затронуты **OPEN-04** (idempotency journal) и проектирование очереди/прогресса `bridge_spec.md`. Без реальных замеров менять контракт bridge нельзя.

## 12. Recommendation

1. Запустить `run.rb` в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS; не закрывать SketchUp до записи `result.json`.
2. Зафиксировать точный результат для 1 MB/10 MB, timeout, progress и закрытия/повторного открытия.
3. Сохранить все четыре evidence-файла и скриншоты; повторить несколько раз при нестабильности.
4. По фактическим данным согласовать с архитектором лимиты payload, chunking, модель очереди/прогресса и поведение при timeout.
