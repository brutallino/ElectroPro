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
| Report status | `Partially Verified` |

## 2. Objective

Проверить фактический механизм Ruby ↔ JavaScript bridge на `UI::HtmlDialog` в SketchUp Pro 2024+ (Windows/macOS): допустимые размеры payload (1 KB / 100 KB / 1 MB / 10 MB) в обе стороны, Unicode RU/UK/EN/спецсимволы, allowlist методов и structured errors/envelopes, idempotency replay по `request_id`, 100 последовательных запросов, 10 in-flight, timeout и поздний ответ, progress через `UI.start_timer` и из блокирующего callback, закрытие/повторное открытие диалога без падения.

Связанные риски: **RISK-14**, **RISK-15**, **RISK-20 (частично)**.

Гипотеза: выбранный механизм bridge выдерживает требуемые payload, Unicode, несколько запросов и корректно переживает закрытие/повторное открытие диалога; ограничения главного потока/таймаутов фиксируются фактически.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; встроенный Ruby, CEF/HtmlDialog, точные версии ОС/CPU/CEF.

Фактическая среда: Linux x86_64 без SketchUp Pro и без CEF-диалога SketchUp. Локально:
- `ruby3.0 -c prototype/P-08_bridge/run.rb` — синтаксис OK (Ruby 3.0.2p107, не SketchUp Ruby);
- `node --check` для `<script>` из `bridge_test.html` — синтаксис OK (Node v18.20.8).

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T21:01:07Z): 14/14 checks PASS.**

- CEF UA: `Chrome/149.0.7827.156 SketchUp Pro/27.0 (PC)`; HtmlDialog `UI::HtmlDialog` работает.
- Payload round-trip: 1 KB `6.1 мс`, 100 KB `8.5 мс`, 1 MB `42.1 мс`, 10 MB `380 мс` — все `exact_match=true`, без обрезки/искажений в обе стороны.
- Unicode RU/UK/EN/спецсимволы: 70 chars, CRC32 `2988351611`, exact match.
- 100 последовательных запросов: `100/100`, order `0..99`, `828.3 мс`, errors=[].
- 10 in-flight `bridge.delayed_echo` с задержками 120–480 мс: `10/10`, `494.1 мс`, ответы пришли в обратном порядке `arrival_order [9..0]`, `request_id` и `payload_index` совпали.
- Idempotency replay: повтор `replay-*` вернул сохранённый ответ, `ruby_received_count=1`, повторного выполнения нет.
- Timeout `bridge.hang`: JS timeout сработал; Ruby подтвердил, что запрос получен (`ruby_received_request=true`), операция не отменена.
- Late response после timeout (`bridge.delayed_echo` 1500 мс): JS timeout сработал, поздний ответ наблюдён безопасно (`late_response_count=1`).
- `bridge.timer_progress` 10 шагов/200 мс: 10 events, total 2046 мс, first delay 210.7 мс, max gap 215.9 мс, emitted elapsed 201.78…2036.75 мс.
- `bridge.blocking_progress` 20 шагов по 100 мс: success, 20 events получено до response, total 2172.6 мс, first delay 117.9 мс, max gap 115.6 мс; **в этом прогоне blocking Ruby callback не заблокировал доставку progress-событий** (все 20 событий дошли до JS до response).
- Close/reopen: `open_count=2`, `on_closed` зафиксирован, dispatch в закрытый диалог `delivered=false` (`after_close_probe`), без исключений/падения; повторное открытие работает.
- Всего 127 request; duplicate request_id обработан replay.

## 7. Measurements

- Payload roundtrip: 1 KB 6.1 мс; 100 KB 8.5 мс; 1 MB 42.1 мс; 10 MB 380 мс.
- Sequential 100: 828.3 мс; in-flight 10: 494.1 мс; arrival_order [9,8,7,6,5,4,3,2,1,0].
- Timer progress: 10 events, total 2046 мс, first delay 210.7 мс, max gap 215.9 мс.
- Blocking progress: 20 events, total 2172.6 мс, first delay 117.9 мс, max gap 115.6 мс, events before response = 20.
- Reopen: open_count=2, closed_events=1, dropped_deliveries=1.

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip` → `P-08_bridge/20261226T210107Z_x64-mswin64_140/{result.json,bridge.log,js_report_initial.json,js_report_reopened.json}` (14/14 PASS).
- Скриншот диалога P-08 в архиве не приложен.

## 9. Findings

- `UI::HtmlDialog` в SketchUp Pro 2027/CEF 149 выдерживает payload до 10 MB в JSON-строке без обрезки; 1 MB и 10 MB проходят успешно. Для production рекомендуется chunking больших списков и лимит на стороне контракта.
- Несколько in-flight запросов корректно разрешаются по `request_id`; порядок ответов не гарантирован (пришли в обратном порядке согласно задержкам), что подтверждает необходимость обработки по `request_id`, а не по порядку.
- Blocking Ruby callback: в run2 события `execute_script` дошли до JS до возврата callback (20/20), несмотря на `sleep`; это отличается от первоначальной гипотезы и требует учёта/проверки на macOS и при более длинных операциях. Timer progress стабилен (max gap ~216 мс).
- `bridge.delayed_echo` в run2 после исправления возвращает `payload_index`, проверка in-flight проходит; в run1 FAIL был дефектом прототипа.
- Закрытие диалога безопасно фиксируется как dropped delivery; повторное открытие создаёт новый диалог (`open_count=2`).
- Не приложены ручной скриншот диалога и UX-проверка прогресса/задержек; в README также рекомендуется проверить закрытие SketchUp во время операции и CEF console. Поэтому `Partially Verified`.

## 10. Status

**Partially Verified (Windows 2027)** — 14/14 автоматических проверок PASS; ручной скриншот/UX/закрытие приложения не приложены; macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-14` и `RISK-15` для Windows 2027 подтверждены: 10 MB payload, Unicode, request_id, in-flight, timeout, late response, progress и close/reopen работают. Зафиксировать в bridge-контракте: ответы неупорядочены → correlation по `request_id`; timeout не отменяет Ruby operation; для больших payload — chunking; поведение blocking callback проверять на macOS/более длинных операциях. `bridge_spec.md` не изменялся.

## 12. Recommendation

1. Приложить скриншот P-08 диалога и провести ручную UX-проверку progress/закрытия приложения; повторить на macOS.
2. Для production ограничить payload/ввести chunking и всегда коррелировать ответы по `request_id`.
3. Не полагаться на блокировку главного потока как механизм прогресса: timer progress предпочтителен (max gap ~216 мс).
