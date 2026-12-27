# Phase 0.8 Validation Report — SketchUp API Prototype Validation

Дата: 2026-12-26  
Статус Phase 0.8: **PHASE 0.8 — COMPLETED WITH BLOCKERS**  
(Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`: прототипы P-01…P-12 выполнены и документированы с evidence; macOS не проверялась; часть ручных проверок и архитектурных решений остаётся блокером; статус `COMPLETED` недопустим)

## A. Executive Summary

Цель Phase 0.8 — практическая проверка архитектурных предположений ElectroPro на реальном SketchUp Pro 2024+ до начала Phase 1. На **Windows x64, SketchUp Pro 2027 (`27.0.267`) / Ruby `3.4.9` / CEF UA Chrome `149.0.7827.156`** выполнены прототипы P-01…P-12 (несколько итераций run1→run4 после исправления дефектов harness), собраны `result.json`, SKP/JSON/CSV/XLSX/логи и скриншот P-12.

Основные результаты Windows 2027:
- **Автоматические проверки PASS** для финальных прогонов: P-01 (3/3 environment + 6/6 JS self-test reports), P-02 (8/8), P-03 (6/6), P-04 (7/7 + ручной scan), P-05 (10/10), P-06 (7/7), P-07 (10/10), P-08 (14/14), P-09 (12/12), P-10 (27/27), P-11 (3/3), P-12 (9/9 + визуальный скриншот).
- **Ключевые подтверждённые факты API SketchUp 2027 / Ruby 3.4.9:**
  - `Sketchup.open_file` в 2027 MDI стабильно работает через `open_file(path, with_status: true, show_version_warning_dialog: false)` после `model.close(true)`; старый однопараметрический вызов на активном файле и `Sketchup.send_action('editUndo:')` (асинхронный) дали ложные сбои в run1.
  - `Sketchup.undo`/`Sketchup.redo` синхронны; Undo откатывает `revision`, хранимую в `AttributeDictionary`, а новая операция после Undo очищает Redo-стек (архитектурное следствие для Q-11/Q-25/OPEN-04).
  - `AttributeDictionary` не сохраняет `Hash` и `nil`-ключи (читаются как отсутствие/nil); JSON-строки chunked работают до 10 000 записей, строки до 5 MB сохраняются после reopen.
  - `persistent_id` сохраняется после save/reopen/Save As/Undo (1000/1000, lookup 0.098 с); `model.guid` меняется после reopen и Save As; copy/paste `P04_Root` создаёт 1000 дублей UUID, сканер обнаруживает 100%.
  - `ComponentDefinition` in-place mutation меняет геометрию всех 200 общих экземпляров, snapshot-атрибуты экземпляра автоматически не меняются — требуется политика иммутабельных версий каталога.
  - HtmlDialog/CEF выдерживает payload до 10 MB, 100 последовательных и 10 in-flight запросов, timeout/late response и close/reopen; blocking Ruby callback в run2 всё же доставил 20/20 progress-событий до response (требует проверки на macOS/длинных операциях).
  - `probe.xlsx` (2 814 байт, 7 entries) генерируется на stdlib `zlib` и проходит структурную/CRC/XML-проверку; сторонние XLSX/ZIP gem в SketchUp Ruby отсутствуют.
  - P-12: RU/UK/EN localization, pluralization, formatting, `Sketchup::Text` save/reopen и DOM 42/42 PASS; визуально глифы подтверждены скриншотом, 3D-аннотации в прототипе частично перекрываются из-за шага размещения.
- **Блокеры/ограничения:** macOS не проверялась (отдельная обязательная платформа); не приложены/не выполнены ручные проверки P-01 (скриншоты/restart), P-05 (UNC/полный restart), P-07 (native Move/Erase/Rotate/Scale), P-08 (скриншот/UX), P-09 (ручной copy/paste дал 0 дублей; Save As через меню), P-11 (открытие XLSX в Excel/LibreOffice); численные performance-бюджеты не утверждены (OPEN-06); OPEN-01/OPEN-02 и механизм монотонной revision (OPEN-04) требуют решения архитектора.
- **Итоговый статус Phase 0.8: `PHASE 0.8 — COMPLETED WITH BLOCKERS`.** Статус `COMPLETED` недопустим без macOS и закрытия перечисленных блокеров.

## B. Scope, Method & Deliverables

### B.1 Scope

- Изолированные прототипы P-01…P-12 в `prototype/` без production-классов ElectroPro.
- Проверка рисков RISK-01…RISK-20 и архитектурных предположений на временных/тестовых моделях и в новых evidence-каталогах.
- Отчёты по каждому прототипу и сводный отчёт Phase 0.8; материалы не меняют ADR-015…ADR-018, Q-01…Q-25, `ElectroPro.zip`.

### B.2 Method

1. Подготовлены harness `prototype/shared/` и README; запуск в Ruby Console / Extension Manager SketchUp Pro 2024+.
2. Каждый прототип пишет `result.json` с checks, measurements и observations; исправления harness (после run1/run2/run3) фиксировались отдельными коммитами и повторялись на Windows 2027.
3. Windows-прогоны: run1 (исходный, выявил дефекты harness/API), run2 (P-01/P-03/P-05/P-07/P-08/P-09/P-10/P-11), run3 (P-02/P-04/P-06/P-12), run4 (финальные P-04/P-06 + ручной P-04 scan).
4. Локально (Linux Ruby 3.2.9) выполнены статические/preflight проверки; они не подменяют SketchUp/Windows/macOS.

### B.3 Deliverables

| Deliverable | Путь | Состояние |
|---|---|---|
| Harness README | `prototype/README.md` | создан/обновлён |
| Общие хелперы | `prototype/shared/{test_helpers,benchmark_helpers,result_helpers}.rb` | созданы; `ruby -c` OK; использованы в run2–run4 |
| P-01 Environment | `prototype/P-01_environment/`, `docs/validation/prototype_results/P-01_environment.md` | `Partially Verified` (Windows 2027) |
| P-02 Storage | `prototype/P-02_storage/`, `P-02_storage.md` | `Verified` (Windows 2027; Hash/nil limitation) |
| P-03 Operations | `prototype/P-03_operations/`, `P-03_operations.md` | `Verified` (Windows 2027; revision rollback finding) |
| P-04 Identity | `prototype/P-04_identity/`, `P-04_identity.md` | `Verified` (Windows 2027 + manual scan) |
| P-05 Persistence | `prototype/P-05_persistence/`, `P-05_persistence.md` | `Partially Verified` (Windows 2027; UNC/restart/macOS pending) |
| P-06 Geometry | `prototype/P-06_geometry/`, `P-06_geometry.md` | `Verified` (Windows 2027) |
| P-07 Geometry Rebuild/Observers | `prototype/P-07_geometry_rebuild/`, `P-07_observers.md` | `Partially Verified` (Windows 2027; native tools pending) |
| P-08 Bridge | `prototype/P-08_bridge/`, `P-08_bridge.md` | `Partially Verified` (Windows 2027; screenshot/UX pending) |
| P-09 Components | `prototype/P-09_components/`, `P-09_components.md` | `Partially Verified` (Windows 2027; manual copy/paste/Save As menu pending) |
| P-10 Performance | `prototype/P-10_performance/`, `P-10_performance.md` | `Verified` (Windows 2027 baseline; budgets OPEN-06) |
| P-11 Export | `prototype/P-11_export/`, `P-11_export.md` | `Partially Verified` (Windows 2027; Excel/LibreOffice manual pending) |
| P-12 Localization | `prototype/P-12_localization/`, `P-12_localization.md` | `Verified` (Windows 2027 + screenshot) |
| Сводный отчёт | `docs/validation/phase_0_8_validation_report.md` | данный документ |
| Инструкция Windows | `docs/validation/sketchup_pro_2027_windows_check.md` | создана; содержит run1–run4 процедуры |

## C. Environment & Platform Matrix

### C.1 Фактическая среда выполнения Windows (run2–run4)

| Параметр | Значение |
|---|---|
| Платформа | Windows x64 (`RUBY_PLATFORM=x64-mswin64_140`, `host_os=mswin64_140`) |
| SketchUp Pro | `27.0.267` (`version_number=2700000267`, `is_pro=true`) |
| Встроенный Ruby | `3.4.9` (`ruby 3.4.9 (2026-03-11 revision 76cca827ab) +PRISM [x64-mswin64_140]`, patchlevel 82) |
| CEF / HtmlDialog | CEF UA `Chrome/149.0.7827.156 SketchUp Pro/27.0 (PC)`; Ruby API CEF-версию не отдаёт |
| stdlib SketchUp Ruby | `csv`, `zlib`, `json`, `rexml/document` доступны; `zip`, `rubyzip`, `write_xlsx`, `caxlsx`, `axlsx`, `nokogiri` отсутствуют |
| Evidence | `ElectroPro_Windows_2027_run2_evidence.zip`, `ElectroPro_Windows_2027_run3_evidence.zip`, `ElectroPro_Windows_2027_run4_evidence.zip`, скриншот P-12, логи run2/run3 |
| Дата | 2026-12-26 |
| Ограничение evidence | Точная сборка Windows и модель CPU/RAM не записаны (Ruby API отдал только `mswin64_140`/`x64`); CEF-версия получена из UA HtmlDialog |

### C.2 Среда подготовки (историческая, не target)

- Linux x86_64, Ruby 3.2.9 (отдельная установка вне SketchUp), Node.js v18.20.8, Python 3.10.12, LibreOffice 7.3.7.2 headless; использовались только для `ruby -c`, JS/JSON синтаксиса, pure-Ruby preflight P-05/P-11/P-12.
- Первый Windows run1 (`ElectroPro_Windows_2027_evidence.zip`) — исторический, выявил дефекты harness; его результаты не являются финальными.

### C.3 Целевые платформы

| Платформа | Требуемые версии | Статус выполнения |
|---|---|---|
| Windows x64 | SketchUp Pro 2024+ (выполнено на 2027 `27.0.267`), встроенный Ruby, CEF/HtmlDialog | **Выполнено (2027)**; P-01…P-12 автоматически пройдены; часть ручных проверок не приложена |
| macOS (arm64/x86_64) | SketchUp Pro 2024+; встроенный Ruby; CEF/HtmlDialog | **Не выполнялось** (нет среды) — блокер Phase 0.8 |

Результаты Windows и macOS не взаимозаменяемы; для macOS требуются отдельные evidence-наборы.

## D. Prototype Execution Summary

| Prototype | Область | Скрипты | Отчёт | Статус Windows 2027 | Фактический запуск / evidence |
|---|---|---|---|---|---|
| P-01 | Environment, extension loading, HtmlDialog | `environment_probe.rb`, extension | `P-01_environment.md` | `Partially Verified` | run2: 3/3 environment, 6/6 JS reports; UI/restart/скриншоты не приложены |
| P-02 | AttributeDictionary types/limits/chunking | `run.rb` | `P-02_storage.md` | `Verified` | run3: 8/8 PASS; Hash/nil unsupported documented |
| P-03 | Operations / abort / Undo / Redo | `run.rb` | `P-03_operations.md` | `Verified` | run2: 6/6 PASS; revision rollback finding |
| P-04 | UUID / persistent_id / Save As | `run.rb`, `scan_duplicates.rb` | `P-04_identity.md` | `Verified` | run4: 7/7 PASS + manual scan 2000/1000 dup |
| P-05 | JSON snapshot / canonical hash / atomic write | `run.rb` | `P-05_persistence.md` | `Partially Verified` | run2: 10/10 PASS; UNC/restart/macOS pending |
| P-06 | Units / raycast / placement | `run.rb` | `P-06_geometry.md` | `Verified` | run4: 7/7 PASS (1000 placements, 0 error) |
| P-07 | Rebuild / observers / reconciliation | `run.rb` | `P-07_observers.md` | `Partially Verified` | run2: 10/10 PASS; native tools pending |
| P-08 | HtmlDialog bridge payload/concurrency/lifecycle | `run.rb`, `bridge_test.html` | `P-08_bridge.md` | `Partially Verified` | run2: 14/14 PASS; screenshot/UX pending |
| P-09 | Definitions / instances / catalog snapshots | `run.rb`, `scan_duplicates.rb` | `P-09_components.md` | `Partially Verified` | run2: 12/12 PASS; manual scan 1000/0 dup, Save As menu pending |
| P-10 | Performance datasets | `run.rb` | `P-10_performance.md` | `Verified` | run2: 27/27 PASS; budgets OPEN-06 |
| P-11 | CSV/XLSX export dependency spike | `run.rb` | `P-11_export.md` | `Partially Verified` | run2: 3/3 PASS; Excel/LibreOffice manual pending |
| P-12 | Localization/formatting/annotations/HtmlDialog | `run.rb`, `dialog.html`, locales | `P-12_localization.md` | `Verified` | run3: 9/9 PASS + визуальный скриншот RU/UK/EN |

## E. Risk Validation Matrix

Windows-статусы основаны на фактических прогонах run2–run4 (SketchUp Pro 2027 Windows). macOS-строки не подтверждены Windows-результатами и остаются **Unverified**.

| Risk | Prototype | Platform | Result | Evidence | Status |
|---|---|---|---|---|---|
| RISK-01 | P-02, P-10 | Windows | P-02 8/8; P-10 27/27; chunked JSON до 20k records; 5 MB strings PASS; budgets не утверждены | `Windows_2027_run3` P-02, `run2` P-10 | Verified |
| RISK-01 | P-02, P-10 | macOS | Not executed | — | Unverified |
| RISK-02 | P-02 | Windows | Types/Float/Unicode/Array PASS; Hash/nil не сохраняются (зафиксировано) | `Windows_2027_run3` P-02 | Verified |
| RISK-02 | P-02 | macOS | Not executed | — | Unverified |
| RISK-03 | P-03 | Windows | abort/commit/nested/Undo/Redo PASS; вложенные операции зафиксированы | `Windows_2027_run3`/`run2` P-03 | Verified |
| RISK-03 | P-03 | macOS | Not executed | — | Unverified |
| RISK-04 | P-03, P-07 | Windows | Undo/Redo восстанавливает геометрию/атрибуты/UUID/persistent_id; 100 cycles 0 fail; revision rollback/Redo-clear требует OPEN-04 | `run2` P-03/P-07 | Verified (API), OPEN-04 architecture |
| RISK-04 | P-03, P-07 | macOS | Not executed | — | Unverified |
| RISK-05 | P-04 | Windows | 1000/1000 persistent_id lookup 0.098 с; Save As/reopen/Undo/instance_path PASS | `Windows_2027_run4` P-04 | Verified |
| RISK-05 | P-04 | macOS | Not executed | — | Unverified |
| RISK-06 | P-04 | Windows | Save As/reopen PASS; manual copy/paste 1000 dup detected; model.guid меняется (зафиксировано) | `run4` P-04 + manual scan | Verified |
| RISK-06 | P-04 | macOS | Not executed | — | Unverified |
| RISK-07 | P-06 | Windows | Max error `1.455e-11 мм`; 1000 placements position error 0.0; orientation dot 1.0 | `Windows_2027_run4` P-06 | Verified |
| RISK-07 | P-06 | macOS | Not executed | — | Unverified |
| RISK-08 | P-06, P-09 | Windows | Raycast top/nested dot=1.0; P-06 nested path; P-09 transforms 40/40 error 0.0 | `run4` P-06, `run2` P-09 | Verified |
| RISK-08 | P-06, P-09 | macOS | Not executed | — | Unverified |
| RISK-09 | P-07, P-10 | Windows | P-07 rebuild 1000 0.291 с, reference preserved; P-10 build/rebuild 20k/15k 6.28/5.79 с | `run2` P-07/P-10 | Verified |
| RISK-09 | P-07, P-10 | macOS | Not executed | — | Unverified |
| RISK-10 | P-07 | Windows | Scripted user move/delete detected, guard 0 unsuppressed, ОС events 21; native tools manual не приложены | `run2` P-07 | Partially Verified |
| RISK-10 | P-07 | macOS | Not executed | — | Unverified |
| RISK-11 | P-05 | Windows | Unsaved policy, Cyrillic path, atomic rename, read-only behavior recorded; UNC/macOS sandbox не проверены | `run2` P-05 | Partially Verified |
| RISK-11 | P-05 | macOS | Not executed | — | Unverified |
| RISK-12 | P-05 | Windows | Simulated failure before manifest preserves old snapshot, orphan cleanup; sidecar survives model Undo | `run2` P-05 | Verified |
| RISK-12 | P-05 | macOS | Not executed | — | Unverified |
| RISK-13 | P-05, P-10, P-11 | Windows | JSON 10k 1.36MB generate 0.010 с/parse 0.011 с/hash 0.151 с; P-10 11MB JSON; stdlib json/digest доступны; max RSS недоступен, budgets не утверждены | `run2` P-05/P-10/P-11 | Partially Verified |
| RISK-13 | P-05, P-10, P-11 | macOS | Not executed | — | Unverified |
| RISK-14 | P-08 | Windows | Payload 1KB–10MB exact, Unicode, 100 seq, 10 in-flight, reopen PASS | `run2` P-08 | Verified |
| RISK-14 | P-08 | macOS | Not executed | — | Unverified |
| RISK-15 | P-08 | Windows | Timeout/late response PASS; timer/blocking progress measured; blocking delivered 20/20 events before response (требует проверки на macOS/длинных операциях) | `run2` P-08 | Verified (Windows), note |
| RISK-15 | P-08 | macOS | Not executed | — | Unverified |
| RISK-16 | P-09 | Windows | 12/12 PASS incl. make_unique/purge/Save As; manual copy/paste scan 1000/0 (не подтвердил дубли), Save As menu не выполнен | `run2` P-09 | Partially Verified |
| RISK-16 | P-09 | macOS | Not executed | — | Unverified |
| RISK-17 | P-04, P-05 | Windows | model.guid changes recorded; Save As/reopen/Undo works; saved_at via observers и полный restart не проверены | `run4` P-04, `run2` P-05 | Partially Verified |
| RISK-17 | P-04, P-05 | macOS | Not executed | — | Unverified |
| RISK-18 | P-01, P-11 | Windows | Environment/stdlib/extension PASS; csv/zlib/json/rexml available, third-party XLSX gems absent; XLSX structural PASS; Excel manual не проверен | `run2` P-01/P-11 | Partially Verified |
| RISK-18 | P-01, P-11 | macOS | Not executed | — | Unverified |
| RISK-19 | P-10 | Windows | 3 datasets × 2 repeats; metrics collected; budgets OPEN-06, variation max 69.5% JSON import parse | `run2` P-10 | Partially Verified |
| RISK-19 | P-10 | macOS | Not executed | — | Unverified |
| RISK-20 | P-01, P-08, P-12 | Windows | P-12 9/9 + DOM 42/42 + screenshot glyphs PASS; P-01/P-08 Unicode PASS | `run3` P-12 + screenshot, `run2` P-01/P-08 | Verified |
| RISK-20 | P-01, P-08, P-12 | macOS | Not executed | — | Unverified |

## F. Verification Performed Locally and on Windows

### F.1 Windows 2027 runtime (target)

- P-01 environment probe 3/3; extension self-test 6/6 passed (run2 log).
- P-02 8/8 (run3); P-03 6/6 (run2); P-04 7/7 + manual scan 2000/1000 (run4); P-05 10/10 (run2); P-06 7/7 (run4); P-07 10/10 (run2); P-08 14/14 (run2); P-09 12/12 (run2); P-10 27/27 (run2); P-11 3/3 (run2); P-12 9/9 + screenshot (run3).
- Все итоговые `result.json` имеют `fatal_error = null`; `summary.checks_failed = 0` у финальных прогонов.
- Исторические дефекты harness, исправленные до финальных прогонов: P-01 `request_id` в ack; P-02 `dict[key]=`/Hash handling; P-03 observer duck-typing + sync Undo/Redo; P-04 path names + duplicate probe; P-05 cleanup orphan + permission probe; P-06 raycast targeting + `Vector3d#*` (cross product, не scalar); P-08 `payload_index`; P-09 `AttributeDictionary#key?`; P-10 fatal result handling; P-12 save/reopen helper; общий `open_file`/Save As helper.

### F.2 Local preflight (не target; historical)

- `ruby -c` всех `.rb` в `prototype/` — PASS; JS `<script>` в 3 HTML — PASS; JSON locale — PASS.
- P-05 pure-Ruby preflight (Ruby 3.2.9): canonical hash PASS; failed manifest preserves old snapshot; новый cleanup-on-failure удаляет orphan `records_r2.json`; retry r3 PASS.
- P-11 pure-Ruby preflight (Ruby 3.2.9 + Python 3.10.12 + LibreOffice 7.3.7.2 Linux headless): CSV PASS; minimal XLSX 2 814 байт, 7 entries, ZIP/CRC/REXML/ElementTree PASS, LibreOffice открыл без ошибки; это не Microsoft Excel/Windows/macOS.
- P-12 pure-logic preflight: 27/27 keys, plural/format/validation PASS.

### F.3 Integrity

- `ElectroPro.zip` SHA-256 остался `2cc38a792dfedd67b13c3336e44ba46d67f2ce4c564c208c50632d298572a6f9`.
- Пользовательские/рабочие SKP не изменялись; evidence создавались только в новых каталогах `C:\ElectroProEvidence\Windows_2027_run{1,2,3,4}`.
- Коммиты harness-исправлений: `2780b91`, `0f8f3ae`, `e15ff77`, `0be5fab` (история доступна в git).

## G. Findings & Open Issues

### G.1 Findings

- **F-01 (High, resolved on Windows / open on macOS):** Windows 2027 automated validation выполнена; macOS не проверялась, поэтому межплатформенная совместимость RUBY/CEF/file I/O не подтверждена.
- **F-02 (High, resolved on Windows):** RISK-01…RISK-20 на Windows имеют подтверждённые результаты; часть (RISK-10/11/13/16/17/18/19) — `Partially Verified` из-за ручных шагов/budgets/macOS. macOS-строки остаются `Unverified`.
- **F-03 (High, API/architecture):** Undo откатывает `revision` в `AttributeDictionary` и очищает Redo-стек при новой операции (`P-03`). Требуется утверждённый механизм монотонной revision/idempotency вне undoable-модели (OPEN-04) до реализации Q-11/Q-17/Q-25.
- **F-04 (High, API limit):** `AttributeDictionary` не сохраняет `Hash` и `nil`-ключи; хранение доменных структур должно быть JSON-string/chunked (P-02 подтвердил 10 000 записей/5 MB). Нужно утвердить формат/пороги.
- **F-05 (Medium, API behavior):** `model.guid` меняется после reopen и Save As; `persistent_id` стабилен и быстр (0.098 с/1000), но copy/paste `P04_Root` дублирует все 1000 UUID; `model.guid` нельзя использовать как project UUID (P-04).
- **F-06 (High, catalog architecture):** in-place изменение общего `ComponentDefinition` меняет геометрию всех 200 экземпляров, даже если snapshot-атрибут не меняется; нужна политика иммутабельных версий определений каталога (P-09; ADR-017/Q-03/Q-20).
- **F-07 (Medium, SketchUp 2027 MDI/open_file):** рабочий паттерн Save As/reopen — `model.close(true)` + `model.save(path)` + `open_file(path, with_status: true, show_version_warning_dialog: false)`; старый overload/открытие активного файла давали `false`/0-байтные файлы. Также зафиксирован случай исчезновения `add_group` после commit в reopened-модели (требует отдельного исследования, не влияет на P-04 run4).
- **F-08 (Medium, bridge):** HtmlDialog/CEF выдерживает 10 MB, timeout/late response, 100 sequential и 10 in-flight; ответы неупорядочены (нужен `request_id`); blocking callback неожиданно доставил 20/20 progress events до response — проверить на macOS и длинных операциях, не полагаться на blocking sleep.
- **F-09 (Medium, file I/O):** Windows NTFS: atomic rename заменяет read-only файл при правах на директорию (direct write при этом EACCES); нужна политика overwrite/доступа; UNC/macOS sandbox/полный restart не проверены.
- **F-10 (Medium, export):** pure-Ruby minimal OOXML+ZIP работает в SketchUp Ruby 3.4.9 (csv/zlib/json/rexml); сторонних XLSX gem нет; Excel/LibreOffice Calc manual compatibility не подтверждена.
- **F-11 (Medium, performance):** baseline Windows получен для 3 датасетов (20k entities/15k segments, SKP 1.26 MB, JSON 11 MB); `Process.times` доступен, max RSS нет; variation small_commercial JSON import parse 69.5% — требуется больше повторов/GC; release budgets не утверждены (OPEN-06).
- **F-12 (Low, UI/layout):** P-12 RU/UK/EN глифы подтверждены скриншотом, DOM 42/42; 3D-аннотации в прототипе перекрываются из-за шага x=300 мм — production layout должен рассчитывать offsets; HtmlDialog `locale_probe` был `en-US` при корректном отображении RU/UK.

### G.2 Открытые вопросы (не решались самостоятельно)

| ID | Статус | Описание | Влияние |
|---|---|---|---|
| OPEN-01 | Open / Unresolved | Семантика multi-circuit `CableCore` (Q-06 TBD) | Требуется решение архитектора до реализации multi-circuit cores |
| OPEN-02 | Open / Working name | `CableInstallationSection` — рабочее имя (Q-05) | Требуется подтверждение/замена имени до schema freeze/Phase 2 |
| OPEN-03 | Partially resolved (Windows) / Open (macOS) | Windows 2027 P-01…P-12 выполнены с evidence; macOS и часть ручных проверок не выполнены | macOS blocker; не начинать Phase 1 без закрытия/решения |
| OPEN-04 | Open / Needs architecture decision | Undo откатывает revision; новая operation после Undo очищает Redo; observers duck-typed; idempotency journal вне Undo; nested operations запрещены | Архитектурно критично для Q-11/Q-17/Q-25/P-03/P-07 |
| OPEN-05 | Partially verified / Open | Atomic/rename на Windows NTFS подтверждён; UNC/macOS sandbox/readonly overwrite/полный restart не проверены; `saved_at` через observers не проверен | P-04/P-05/P-07 |
| OPEN-06 | Open / Deferred | Численные performance/release бюджеты и chunking thresholds | P-02/P-05/P-10/P-11 → решение архитектора |
| OPEN-07 | Open / Deferred | Структура production-каталогов и lint/dependency rules | Phase 1 scaffolding |
| OPEN-08 | Open / Architecture | Иммутабельные версии `ComponentDefinition`/каталога при in-place mutation | ADR-017/Q-03/Q-20/P-09 |

## H. Blockers, Next Steps & Decision Requests

### H.1 Блокеры

- **macOS:** не выполнена ни одна P-проверка; Windows-результаты не заменяют macOS (CEF/Qt-переход 2027, file I/O/sandbox, пути, шрифты).
- **Ручные проверки без evidence:** P-01 скриншоты Extension Manager/меню/toolbar/диалога и полный перезапуск; P-05 UNC/полный restart; P-07 native Move/Erase/Rotate/Scale + Undo; P-08 скриншот/UX; P-09 ручной copy/paste дублей (run2 scan дал 0 дублей) и Save As через меню; P-11 открытие `probe.xlsx` в Microsoft Excel/LibreOffice Calc.
- **Архитектурные решения:** OPEN-04 (монотонная revision/idempotency/Undo/Redo), OPEN-06 (performance/chunking budgets), OPEN-08 (иммутабельные определения каталога), OPEN-01/OPEN-02.
- **Memory metrics:** max RSS недоступен через Ruby `Process.times`; для бюджета памяти нужен внешний механизм.

### H.2 Следующие шаги

1. Повторить P-01…P-12 на macOS (SketchUp Pro 2024+/2027) с отдельным evidence; проверить CEF/Qt, open_file/Save As, file I/O, UploadDialog, P-08/P-12 visual.
2. Закрыть перечисленные ручные проверки Windows и приложить скриншоты/логи к соответствующим evidence-наборам.
3. Передать архитектору findings F-03/F-04/F-06/F-10/F-11 и OPEN-04/OPEN-06/OPEN-08; утвердить политику revision, формат атрибутов, версионирование определений, XLSX-подход и численные бюджеты.
4. Повторить P-10/P-02/P-05 после утверждения бюджета и стабилизации GC; добавить внешний memory monitoring.
5. Не начинать Phase 1 до явного решения по OPEN-01/OPEN-02 и критическим OPEN-04/OPEN-08 и закрытия macOS-блокера.

### H.3 Требуемые решения архитектора

- Утверждение механизма монотонной revision/idempotency при Undo/Redo (OPEN-04).
- Утверждение правил хранения Hash/nil через JSON-string/chunking и canonical JSON/SHA-256 правил.
- Утверждение численных release/performance бюджетов и chunking thresholds (OPEN-06).
- Утверждение политики иммутабельных версий `ComponentDefinition`/каталога (OPEN-08).
- Решение по multi-sheet XLSX (Q-23): pure-Ruby OOXML vs зависимость/иной вариант.
- Решение по OPEN-01 (`CableCore`) и OPEN-02 (`CableInstallationSection`).

## I. Final Phase 0.8 Status

**Итоговый статус: `PHASE 0.8 — COMPLETED WITH BLOCKERS`**

Обоснование: на Windows x64 (SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`) все 12 прототипов P-01…P-12 выполнены с evidence; финальные автоматические проверки пройдены (P-01 3/3 + 6 JS reports, P-02 8/8, P-03 6/6, P-04 7/7 + manual scan, P-05 10/10, P-06 7/7, P-07 10/10, P-08 14/14, P-09 12/12, P-10 27/27, P-11 3/3, P-12 9/9 + screenshot). RISK-01…RISK-20 для Windows имеют подтверждённые результаты/ограничения, задокументированные в отчётах.

Статус `Completed` не присвоен, поскольку: (1) macOS не проверялась и остаётся обязательной отдельной платформой; (2) не закрыты ручные проверки P-01/P-05/P-07/P-08/P-09/P-11; (3) требуются явные решения архитектора по OPEN-04 (revision/Undo/Redo), OPEN-06 (budgets), OPEN-08 (иммутабельные определения), XLSX-подходу и OPEN-01/OPEN-02; (4) max RSS/реестр доказательств Windows CPU/OS build неполон. Поэтому Phase 0.8 завершена с зафиксированными блокерами, но не может считаться полностью закрытой для перехода к Phase 1.
