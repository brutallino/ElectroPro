# P-05 — JSON Snapshot, Canonical Hash, Conflict & Atomic Write

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-05 |
| Area | `.electropro/` sidecar, manifest, domain files, canonical JSON/SHA-256, atomic temp→validate→rename, sync state, file I/O policies |
| Scripts | `prototype/P-05_persistence/run.rb` |
| Instructions | `prototype/P-05_persistence/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить формирование JSON snapshot и canonical hash, запись sidecar `.electropro/` (manifest + доменные файлы), атомарную последовательность temp → validation → rename с сохранением старого snapshot при сбое, повтор экспорта и sync state, а также политики для unsaved model, Save As, кириллических путей, прав доступа и внешних файловых операций вне SketchUp Operation.

Связанные риски: **RISK-11**, **RISK-12**, **RISK-13**, **RISK-17 (частично)**.

Гипотеза: можно надёжно формировать канонический snapshot, атомарно писать файлы и восстанавливать sync-состояние без порчи существующего snapshot при сбое.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; для путей: локальная ФС, кириллица/Unicode, UNC/сетевой путь (Windows), права доступа, Save As и unsaved-модель.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально установлен Ruby 3.2.9 (не SketchUp Ruby); выполнены проверка синтаксиса `prototype/P-05_persistence/run.rb` и pure-Ruby preflight функций `canonical_json`, `write_snapshot`, `atomic_write` на временном каталоге вне репозитория (SketchUp-модель и целевые ОС не использовались).

## 4. Test Cases

1. Unsaved model (`model.path` пуст): отсутствие sidecar-политики/записи в неожиданное место.
2. Canonical JSON hash: независимость от порядка ключей, чувствительность к изменению значимого поля, равенство SHA-256, round-trip JSON.
3. Первичная запись snapshot: создание `.electropro/`, `manifest.json`, доменного файла, валидация.
4. Обязательный сценарий сбоя: изменить данные → начать экспорт → инъекция ошибки до rename → старый snapshot/manifest не повреждены.
5. Retry экспорта: новая запись заменяет snapshot, manifest/domain файлы валидны, sync state достигает `SYNCED`.
6. Поведение замены существующего destination (Windows/macOS).
7. Путь с кириллицей/Unicode: запись и чтение JSON без искажений.
8. Права доступа: фиксация фактического поведения при ошибке записи.
9. Проверка, что файловые операции остаются вне SketchUp Operation и не откатываются/не ломаются при model Undo.
10. Чтение sync-state после симулированного перезапуска.
11. Дополнительно вручную: Windows UNC/сетевой путь (`ELECTROPRO_P05_UNC_PATH`), замена существующего файла; macOS права/кириллица/rename; полный перезапуск SketchUp.

## 5. Expected Results

- Одинаковые логические данные дают одинаковый SHA-256 независимо от порядка ключей и нестабильных timestamp-полей; изменение значимого поля меняет hash;
- JSON round-trip → запись → чтение → hash идентичен;
- сбой до rename оставляет старый валидный snapshot и manifest неизменными, temp/partial не подменяет его;
- retry успешно достигает `SYNCED`, manifest указывает корректные revision/content_hash;
- кириллический путь работает; `model.path.nil?` имеет явную безопасную политику;
- внешние файловые операции не выполняются внутри SketchUp Operation;
- поведение существующего destination и прав доступа задокументировано.

## 6. Actual Results

Реальный запуск в SketchUp **не выполнялся**. Ни один файловый/rename/sync-сценарий не проверен на Windows/macOS и в SketchUp Ruby.

Локальная проверка:
- `ruby -c prototype/P-05_persistence/run.rb` (Ruby 3.2.9) — синтаксис OK;
- pure-Ruby preflight `canonical_json`: одинаковый hash при разном порядке ключей (true), изменение значимого поля меняет hash (true), sample JSON `{"a":[2,{"x":true,"y":1.5}],"b":1}`, SHA-256 `d4e0442d4e8b7d5bb55bd136b315d3ecbf60eece2533c008ee956b2676f117fa`;
- `write_snapshot`: первичная запись `manifest.json` + `data/records_r1.json` успешна; инъекция сбоя перед rename манифеста (`fail_before_rename: true`) вернула `ok=false, stage=manifest`, старые `manifest.json` и `records_r1.json` не изменились, скрытых temp-файлов не осталось; retry создал `manifest.json` с revision=3 и новым data-файлом;
- наблюдение: после сбоя манифеста новый файл `data/records_r2.json` остался в каталоге как orphan (не упомянут в manifest), т.к. `write_snapshot` пишет data раньше manifest и не удаляет его при сбое manifest.

Это не подтверждает поведение SketchUp файловых API, Windows/macOS rename, прав доступа и UNC.

## 7. Measurements

Время generate/parse/hash, записи файлов, размера snapshot и SKP **не получено**. Canonical-правила для float/Unicode остаются черновиком до фактических результатов и утверждения архитектором.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-05_persistence/run.rb`;
- `prototype/P-05_persistence/README.md`.

Планируемые evidence:
- `docs/validation/prototype_results/evidence/P-05_persistence/<timestamp>_<platform>/result.json`;
- каталог `.electropro/` с manifest/domain files и тестовыми вариантами;
- скриншоты/логи UNC, прав доступа и полного перезапуска SketchUp.

Локальный pure-Ruby preflight выполнялся во временном каталоге вне репозитория (`/tmp/opencode/preflight_ruby_out/sidecar`); в репозиторий артефакты не добавлялись. Фактические evidence-файлы SketchUp/Windows/macOS отсутствуют из-за блокировки.

## 9. Findings

- Скрипт реализует требуемую последовательность temp → validate → rename и инъекцию сбоя до rename; локальный pure-Ruby preflight подтвердил сохранность старого manifest/r1 при сбое, но проверка на реальной ФС Windows/macOS ещё не выполнена.
- Локальный preflight выявил побочный эффект: при ошибке записи manifest уже записанный новый `data/records_r*.json` остаётся orphan-файлом. Существующий snapshot не повреждён, но при повторных сбоях возможно накопление неиспользуемых файлов; в production/spec нужно предусмотреть очистку/GC или иной порядок staging. Это замечание к прототипу, а не подтверждённое ограничение SketchUp API.
- Canonical JSON черновик покрывает детерминированный порядок ключей и SHA-256, но правила чисел/Float и нестабильных timestamp требуют утверждения архитектором после P-05/P-10.
- Поведение `File.rename` при существующем destination на Windows и работа с UNC/сетевыми дисками остаются непроверенными.
- Вопрос отслеживания сохранения SKP (`saved_at`, Save As) частично относится к RISK-17 и в этом прототипе не даёт окончательного ответа.

## 10. Status

**Blocked** — скрипт подготовлен, но реальный запуск в SketchUp Pro 2024+ Windows/macOS недоступен.

## 11. Architecture Impact

Подтверждённых изменений нет. **RISK-11**, **RISK-12**, **RISK-13** и часть **RISK-17** остаются **Unverified**; затронуты **OPEN-05** и **OPEN-06** (canonical rules) без изменения ADR/Q-13–Q-15/Q-25.

## 12. Recommendation

1. Запустить `run.rb` в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Дополнительно выполнить ручные проверки UNC, прав доступа, замены существующего файла и полного перезапуска SketchUp.
3. Сохранить `result.json`, `.electropro`-файлы, логи/скриншоты и версии окружения.
4. Передать архитектору черновик canonical JSON и фактические ограничения ФС для утверждения правил хеширования и атомарной записи.
