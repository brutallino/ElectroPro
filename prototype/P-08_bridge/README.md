# P-08 — HtmlDialog Bridge: Payload, Lifecycle & Concurrency

## Цель

Проверить фактический механизм `UI::HtmlDialog` + `add_action_callback` + `execute_script` на SketchUp Pro 2024+ (Windows/macOS): лимиты payload, Unicode, порядок/конкурентность запросов, timeout, progress и закрытие/повторное открытие диалога.

## Запуск

1. Запустите SketchUp Pro 2024+ с **новой пустой моделью**.
2. Откройте `Extensions → Developer → Ruby Console`.
3. Выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-08_bridge/run.rb'
   ```
4. Диалог `ElectroPro Prototype P-08 Bridge` откроется автоматически и запустит серию тестов:
   - payload 1 KB, 100 KB, 1 MB, 10 MB в обе стороны;
   - Unicode RU/UK/EN/спецсимволы;
   - 100 последовательных запросов;
   - 10 in-flight запросов с разными задержками;
   - повтор `request_id` (idempotency replay);
   - timeout на JS и поздний ответ Ruby;
   - progress через `UI.start_timer` (~2 с);
   - progress из блокирующего Ruby callback (~2 с);
   - закрытие диалога, попытка доставки в закрытый диалог и повторное открытие.
5. После завершения в диалоге появится статус `Full suite finished; result.json written.` Не закрывайте SketchUp до записи результата; сделайте скриншот диалога и, при необходимости, Ruby Console.
6. Результаты пишутся в `docs/validation/prototype_results/evidence/P-08_bridge/<timestamp>_<platform>/`:
   - `bridge.log` — журнал Ruby;
   - `js_report_initial.json`, `js_report_reopened.json`;
   - `result.json` — итог после reopen-сессии.
7. Для исследования дополнительно проверьте вручную:
   - наличие/отсутствие задержки отрисовки в progress-тестах;
   - поведение при закрытии окна SketchUp во время операции;
   - отображение предупреждений/ошибок CEF в консоли разработчика (если доступно).

## Что фиксируется

- фактический максимальный прошедший размер payload в каждую сторону;
- точные ошибки/таймауты при превышении;
- время round-trip для каждого размера;
- порядок и корректность `request_id` при последовательных и параллельных запросах;
- поведение timeout: JS-ошибка и подтверждение, что Ruby callback не отменён;
- задержки доставки progress-событий (`max_event_gap_ms`, `first_event_delay_ms`);
- количество открытий диалога, события закрытия, безопасность доставки в закрытый диалог.

## Критерии

- payload минимум 100 KB, целевой 1 MB проходит без обрезки в обе стороны;
- RU/UK Unicode без искажений;
- 100 последовательных и 10 in-flight запросов получают корректные ответы с совпадающим `request_id`;
- закрытие диалога во время запроса не роняет SketchUp/Ruby, повторное открытие работает;
- timeout и невозможность отмены Ruby operation задокументированы;
- поведение progress при блокирующем callback зафиксировано фактическими измерениями.

## Текущий статус

`Blocked`: нет SketchUp Pro 2024+ Windows/macOS. Скрипты подготовлены, не выполнялись.
