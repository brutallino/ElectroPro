# Phase 0.8 Validation Report — SketchUp API Prototype Validation

Дата: 2026-12-26  
Статус Phase 0.8: **PHASE 0.8 — NOT COMPLETED**  
(подготовлены изолированные прототипы P-01…P-12, README и 12 отчётов; реальные запуски в SketchUp Pro 2024+ на Windows/macOS не выполнялись)

## A. Executive Summary

Цель Phase 0.8 — практическая проверка архитектурных предположений ElectroPro на реальном SketchUp Pro 2024+ (Windows и macOS) до начала Phase 1. В рамках текущей сессии подготовлена полная изолированная инфраструктура прототипов в `prototype/`, инструкции запуска и 12 отчётов в `docs/validation/prototype_results/`.

Основные результаты:
- Создан общий harness `prototype/shared/` (`test_helpers.rb`, `benchmark_helpers.rb`, `result_helpers.rb`) с защитой от изменения пользовательских/рабочих моделей и перезаписи файлов, сбором environment metadata и записью JSON/логов.
- Реализованы все 12 прототипов: P-01 (`P-01_environment`), P-02 (`P-02_storage`), P-03 (`P-03_operations`), P-04 (`P-04_identity`), P-05 (`P-05_persistence`), P-06 (`P-06_geometry`), P-07 (`P-07_geometry_rebuild`, отчёт `P-07_observers.md`), P-08 (`P-08_bridge`), P-09 (`P-09_components`), P-10 (`P-10_performance`), P-11 (`P-11_export`), P-12 (`P-12_localization`). Для каждого есть `README.md` с порядком запуска, ручными проверками и критериями.
- Созданы 12 отчётов `docs/validation/prototype_results/P-01_environment.md` … `P-12_localization.md` по 12-раздельному шаблону; все имеют честный статус **Blocked**.
- Локально выполнены только статические/preflight проверки (не SketchUp runtime):
  - установлен локальный Ruby 3.2.9 (собран из исходников в `~/.local/opt/ruby-3.2.9`, symlink в `~/.local/bin/ruby`; **не** встроенный Ruby SketchUp) с CSV 3.2.6, JSON 2.6.3, Zlib 3.0.0, REXML 3.3.9;
  - синтаксис всех 19 `.rb`-файлов через Ruby 3.2.9 (ранее также Ruby 3.0.2p107) — OK;
  - синтаксис `<script>` в 3 HTML-диалогах (`P-01`, `P-08`, `P-12`) через Node.js v18.20.8 — OK;
  - JSON locale-файлы P-12 — OK;
  - pure-Ruby preflight P-11 (CSV round-trip, minimal OOXML+ZIP XLSX, ZIP CRC, Python `zipfile`/`ElementTree`, REXML 3.3.9, открытие LibreOffice 7.3.7.2 headless), pure-logic preflight P-12 (валидация, fallback, pluralization, formatting) и pure-Ruby preflight P-05 (`canonical_json`/`write_snapshot` с инъекцией сбоя) — пройдены локально и явно НЕ засчитаны как результаты SketchUp/Windows/macOS;
  - подготовлена инструкция проверки SketchUp Pro 2027 на Windows: `docs/validation/sketchup_pro_2027_windows_check.md`.
- В среде выполнения отсутствуют SketchUp Pro 2024+ на Windows/macOS, SketchUp GUI/CEF и встроенный Ruby SketchUp. Поэтому реальные API-прототипы не запускались, измерения не получены, все **RISK-01…RISK-20 остаются Unverified**, а итоговый статус Phase 0.8 — **NOT COMPLETED**.
- Утверждённая архитектура, ADR-015…ADR-018, Q-01…Q-25 и исторические документы не изменялись. `ElectroPro.zip` не изменялся (SHA-256 `2cc38a792dfedd67b13c3336e44ba46d67f2ce4c564c208c50632d298572a6f9`).

## B. Scope, Method & Deliverables

### B.1 Scope

- Подготовка изолированных прототипов P-01…P-12 в `prototype/` без production-классов ElectroPro.
- Проверка рисков RISK-01…RISK-20 и архитектурных предположений только на временных/тестовых моделях и в новых evidence-каталогах.
- Формирование отчётов по каждому прототипу и сводного отчёта Phase 0.8.
- Запрет: изменение пользовательских SKP/рабочих проектов/архива `ElectroPro.zip`, production-реализация, самостоятельное изменение ADR/Q/OPEN-01/OPEN-02.

### B.2 Method

1. Подготовлены harness-хелперы и README для запуска в Ruby Console / Extension Manager на SketchUp Pro 2024+.
2. Каждый прототип содержит автоматические проверки (`checks`) с записью `result.json`, измерений и дополнительных артефактов в `docs/validation/prototype_results/evidence/<P-XX>/<timestamp>_<platform>/` (переопределяется `ELECTROPRO_PROTO_RESULTS_DIR`).
3. Для рисков с ручной частью (native tools, copy/paste, Excel/LibreOffice, визуальный рендер шрифтов) в README добавлены обязательные ручные шаги.
4. В текущей среде выполнены только локальная статическая проверка синтаксиса и pure-Ruby/preflight-проверки, не затрагивающие SketchUp API. Реальные запуски отложены до появления целевых машин.

### B.3 Deliverables

| Deliverable | Путь | Состояние |
|---|---|---|
| Harness README | `prototype/README.md` | создан |
| Общие хелперы | `prototype/shared/{test_helpers,benchmark_helpers,result_helpers}.rb` | созданы, синтаксис OK |
| P-01 Environment | `prototype/P-01_environment/`, `docs/validation/prototype_results/P-01_environment.md` | скрипты/README/отчёт созданы; `Blocked` |
| P-02 Storage | `prototype/P-02_storage/`, `P-02_storage.md` | скрипт/README/отчёт созданы; `Blocked` |
| P-03 Operations | `prototype/P-03_operations/`, `P-03_operations.md` | скрипт/README/отчёт созданы; `Blocked` |
| P-04 Identity | `prototype/P-04_identity/`, `P-04_identity.md` | скрипты/README/отчёт созданы; `Blocked` |
| P-05 Persistence | `prototype/P-05_persistence/`, `P-05_persistence.md` | скрипт/README/отчёт созданы; `Blocked` |
| P-06 Geometry | `prototype/P-06_geometry/`, `P-06_geometry.md` | скрипт/README/отчёт созданы; `Blocked` |
| P-07 Geometry Rebuild/Observers | `prototype/P-07_geometry_rebuild/`, `P-07_observers.md` | скрипт/README/отчёт созданы; `Blocked` |
| P-08 Bridge | `prototype/P-08_bridge/`, `P-08_bridge.md` | скрипты/HTML/README/отчёт созданы; `Blocked` |
| P-09 Components | `prototype/P-09_components/`, `P-09_components.md` | скрипты/README/отчёт созданы; `Blocked` |
| P-10 Performance | `prototype/P-10_performance/`, `P-10_performance.md` | скрипт/README/отчёт созданы; `Blocked` |
| P-11 Export | `prototype/P-11_export/`, `P-11_export.md` | скрипт/README/отчёт созданы; `Blocked` (локальный preflight OK) |
| P-12 Localization | `prototype/P-12_localization/`, `P-12_localization.md` | скрипт/HTML/locales/README/отчёт созданы; `Blocked` (локальный preflight OK) |
| Сводный отчёт | `docs/validation/phase_0_8_validation_report.md` | данный документ |
| Инструкция Windows | `docs/validation/sketchup_pro_2027_windows_check.md` | создана (SketchUp Pro 2027 на Windows) |

## C. Environment & Platform Matrix

### C.1 Фактическая среда подготовки

| Параметр | Значение |
|---|---|
| ОС | Linux x86_64 (среда агента) |
| SketchUp Pro | отсутствует |
| SketchUp GUI / CEF | отсутствуют |
| Встроенный Ruby SketchUp | отсутствует |
| Ruby для локальной проверки | 3.2.9 (собран локально в `~/.local/opt/ruby-3.2.9`, symlink `~/.local/bin/ruby`; не является Ruby SketchUp); ранее также 3.0.2p107 из `/tmp/opencode/ruby_pkgs/root` |
| Ruby gems/stdlib (локально) | CSV 3.2.6, JSON 2.6.3, Zlib 3.0.0, REXML 3.3.9, Digest 3.1.1, Date 3.3.3, OpenSSL 3.1.0, Psych 5.0.1 |
| Node.js | v18.20.8 (только JS syntax check) |
| Python | 3.10.12 (ZIP/XML preflight P-11) |
| LibreOffice | 7.3.7.2 (Linux, headless; только локальная проверка открытия `probe.xlsx`) |
| Дата проверки | 2026-12-26 |

### C.2 Целевые платформы (обязательны для завершения Phase 0.8)

| Платформа | Требуемые версии | Статус выполнения |
|---|---|---|
| Windows x64 | SketchUp Pro 2024 (минимум) + актуальная поддерживаемая; встроенный Ruby; CEF/HtmlDialog; точные версии ОС/CPU | **Не выполнялось** (нет среды) |
| macOS (arm64/x86_64 по доступности) | SketchUp Pro 2024 (минимум) + актуальная поддерживаемая; встроенный Ruby; CEF/HtmlDialog; точные версии ОС/CPU | **Не выполнялось** (нет среды) |

Результаты Windows и macOS не считаются взаимозаменяемыми; для каждого прототипа требуются отдельные evidence-наборы.

## D. Prototype Execution Summary

| Prototype | Область | Скрипты | Отчёт | Статус | Фактический запуск |
|---|---|---|---|---|---|
| P-01 | Environment, extension loading, HtmlDialog | `environment_probe.rb`, extension | `P-01_environment.md` | `Blocked` | нет |
| P-02 | AttributeDictionary types/limits/chunking | `run.rb` | `P-02_storage.md` | `Blocked` | нет |
| P-03 | Operations / abort / Undo / Redo | `run.rb` | `P-03_operations.md` | `Blocked` | нет |
| P-04 | UUID / persistent_id / Save As | `run.rb`, `scan_duplicates.rb` | `P-04_identity.md` | `Blocked` | нет |
| P-05 | JSON snapshot / canonical hash / atomic write | `run.rb` | `P-05_persistence.md` | `Blocked` | нет |
| P-06 | Units / raycast / placement | `run.rb` | `P-06_geometry.md` | `Blocked` | нет |
| P-07 | Rebuild / observers / reconciliation | `run.rb` | `P-07_observers.md` | `Blocked` | нет |
| P-08 | HtmlDialog bridge payload/concurrency/lifecycle | `run.rb`, `bridge_test.html` | `P-08_bridge.md` | `Blocked` | нет |
| P-09 | Definitions / instances / catalog snapshots | `run.rb`, `scan_duplicates.rb` | `P-09_components.md` | `Blocked` | нет |
| P-10 | Performance datasets | `run.rb` | `P-10_performance.md` | `Blocked` | нет |
| P-11 | CSV/XLSX export dependency spike | `run.rb` | `P-11_export.md` | `Blocked` | нет (только локальный pure-Ruby preflight) |
| P-12 | Localization/formatting/annotations/HtmlDialog | `run.rb`, `dialog.html`, locales | `P-12_localization.md` | `Blocked` | нет (только локальный pure-logic preflight) |

## E. Risk Validation Matrix

Все целевые результаты по Windows и macOS — **Not executed**; все риски — **Unverified**. Evidence указывает на отчёт прототипа и подготовленные скрипты; реальные evidence-файлы (result.json, SKP, скриншоты) отсутствуют до запуска в SketchUp.

| Risk | Prototype | Platform | Result | Evidence | Status |
|---|---|---|---|---|---|
| RISK-01 | P-02, P-10 | Windows | Not executed | `prototype/P-02_storage/`, `prototype/P-10_performance/`, `prototype_results/P-02_storage.md`, `P-10_performance.md` | Unverified |
| RISK-01 | P-02, P-10 | macOS | Not executed | `prototype/P-02_storage/`, `prototype/P-10_performance/`, `prototype_results/P-02_storage.md`, `P-10_performance.md` | Unverified |
| RISK-02 | P-02 | Windows | Not executed | `prototype/P-02_storage/`, `prototype_results/P-02_storage.md` | Unverified |
| RISK-02 | P-02 | macOS | Not executed | `prototype/P-02_storage/`, `prototype_results/P-02_storage.md` | Unverified |
| RISK-03 | P-03 | Windows | Not executed | `prototype/P-03_operations/`, `prototype_results/P-03_operations.md` | Unverified |
| RISK-03 | P-03 | macOS | Not executed | `prototype/P-03_operations/`, `prototype_results/P-03_operations.md` | Unverified |
| RISK-04 | P-03, P-07 | Windows | Not executed | `prototype/P-03_operations/`, `prototype/P-07_geometry_rebuild/`, `prototype_results/P-03_operations.md`, `P-07_observers.md` | Unverified |
| RISK-04 | P-03, P-07 | macOS | Not executed | `prototype/P-03_operations/`, `prototype/P-07_geometry_rebuild/`, `prototype_results/P-03_operations.md`, `P-07_observers.md` | Unverified |
| RISK-05 | P-04 | Windows | Not executed | `prototype/P-04_identity/`, `prototype_results/P-04_identity.md` | Unverified |
| RISK-05 | P-04 | macOS | Not executed | `prototype/P-04_identity/`, `prototype_results/P-04_identity.md` | Unverified |
| RISK-06 | P-04 | Windows | Not executed | `prototype/P-04_identity/`, `prototype_results/P-04_identity.md` | Unverified |
| RISK-06 | P-04 | macOS | Not executed | `prototype/P-04_identity/`, `prototype_results/P-04_identity.md` | Unverified |
| RISK-07 | P-06 | Windows | Not executed | `prototype/P-06_geometry/`, `prototype_results/P-06_geometry.md` | Unverified |
| RISK-07 | P-06 | macOS | Not executed | `prototype/P-06_geometry/`, `prototype_results/P-06_geometry.md` | Unverified |
| RISK-08 | P-06, P-09 | Windows | Not executed | `prototype/P-06_geometry/`, `prototype/P-09_components/`, `prototype_results/P-06_geometry.md`, `P-09_components.md` | Unverified |
| RISK-08 | P-06, P-09 | macOS | Not executed | `prototype/P-06_geometry/`, `prototype/P-09_components/`, `prototype_results/P-06_geometry.md`, `P-09_components.md` | Unverified |
| RISK-09 | P-07, P-10 | Windows | Not executed | `prototype/P-07_geometry_rebuild/`, `prototype/P-10_performance/`, `prototype_results/P-07_observers.md`, `P-10_performance.md` | Unverified |
| RISK-09 | P-07, P-10 | macOS | Not executed | `prototype/P-07_geometry_rebuild/`, `prototype/P-10_performance/`, `prototype_results/P-07_observers.md`, `P-10_performance.md` | Unverified |
| RISK-10 | P-07 | Windows | Not executed | `prototype/P-07_geometry_rebuild/`, `prototype_results/P-07_observers.md` | Unverified |
| RISK-10 | P-07 | macOS | Not executed | `prototype/P-07_geometry_rebuild/`, `prototype_results/P-07_observers.md` | Unverified |
| RISK-11 | P-05 | Windows | Not executed | `prototype/P-05_persistence/`, `prototype_results/P-05_persistence.md` | Unverified |
| RISK-11 | P-05 | macOS | Not executed | `prototype/P-05_persistence/`, `prototype_results/P-05_persistence.md` | Unverified |
| RISK-12 | P-05 | Windows | Not executed | `prototype/P-05_persistence/`, `prototype_results/P-05_persistence.md` | Unverified |
| RISK-12 | P-05 | macOS | Not executed | `prototype/P-05_persistence/`, `prototype_results/P-05_persistence.md` | Unverified |
| RISK-13 | P-05, P-10 | Windows | Not executed | `prototype/P-05_persistence/`, `prototype/P-10_performance/`, `prototype_results/P-05_persistence.md`, `P-10_performance.md` | Unverified |
| RISK-13 | P-05, P-10 | macOS | Not executed | `prototype/P-05_persistence/`, `prototype/P-10_performance/`, `prototype_results/P-05_persistence.md`, `P-10_performance.md` | Unverified |
| RISK-14 | P-08 | Windows | Not executed | `prototype/P-08_bridge/`, `prototype_results/P-08_bridge.md` | Unverified |
| RISK-14 | P-08 | macOS | Not executed | `prototype/P-08_bridge/`, `prototype_results/P-08_bridge.md` | Unverified |
| RISK-15 | P-08 | Windows | Not executed | `prototype/P-08_bridge/`, `prototype_results/P-08_bridge.md` | Unverified |
| RISK-15 | P-08 | macOS | Not executed | `prototype/P-08_bridge/`, `prototype_results/P-08_bridge.md` | Unverified |
| RISK-16 | P-09 | Windows | Not executed | `prototype/P-09_components/`, `prototype_results/P-09_components.md` | Unverified |
| RISK-16 | P-09 | macOS | Not executed | `prototype/P-09_components/`, `prototype_results/P-09_components.md` | Unverified |
| RISK-17 | P-04, P-05 | Windows | Not executed | `prototype/P-04_identity/`, `prototype/P-05_persistence/`, `prototype_results/P-04_identity.md`, `P-05_persistence.md` | Unverified |
| RISK-17 | P-04, P-05 | macOS | Not executed | `prototype/P-04_identity/`, `prototype/P-05_persistence/`, `prototype_results/P-04_identity.md`, `P-05_persistence.md` | Unverified |
| RISK-18 | P-01, P-11 | Windows | Not executed | `prototype/P-01_environment/`, `prototype/P-11_export/`, `prototype_results/P-01_environment.md`, `P-11_export.md` | Unverified |
| RISK-18 | P-01, P-11 | macOS | Not executed | `prototype/P-01_environment/`, `prototype/P-11_export/`, `prototype_results/P-01_environment.md`, `P-11_export.md` | Unverified |
| RISK-19 | P-10 | Windows | Not executed | `prototype/P-10_performance/`, `prototype_results/P-10_performance.md` | Unverified |
| RISK-19 | P-10 | macOS | Not executed | `prototype/P-10_performance/`, `prototype_results/P-10_performance.md` | Unverified |
| RISK-20 | P-01, P-08, P-12 | Windows | Not executed | `prototype/P-01_environment/`, `prototype/P-08_bridge/`, `prototype/P-12_localization/`, `prototype_results/P-01_environment.md`, `P-08_bridge.md`, `P-12_localization.md` | Unverified |
| RISK-20 | P-01, P-08, P-12 | macOS | Not executed | `prototype/P-01_environment/`, `prototype/P-08_bridge/`, `prototype/P-12_localization/`, `prototype_results/P-01_environment.md`, `P-08_bridge.md`, `P-12_localization.md` | Unverified |

## F. Verification Performed Locally (Non-Target Preflight)

Все проверки ниже выполнены вне SketchUp и **не** меняют статусы RISK/P-прототипов.

1. **Ruby:** локально установлен Ruby 3.2.9 (сборка из исходников, `~/.local/opt/ruby-3.2.9`); проверены `ruby -v`, `gem list`, require `json/csv/zlib/digest/date/fileutils/tempfile/time/rbconfig/rexml/document/securerandom/openssl/psych/fiddle/set` — все обязательные библиотеки доступны; REXML 3.3.9.
2. **Ruby syntax:** все 19 `.rb`-файлов в `prototype/` проверены `ruby -c` (Ruby 3.2.9; ранее также 3.0.2p107) — ошибок нет.
3. **JS syntax:** `<script>` из `P-01/.../dialog.html`, `P-08/bridge_test.html`, `P-12/dialog.html` проверены `node --check` (Node v18.20.8) — ошибок нет.
4. **JSON:** `P-12/locales/{en,ru,uk}.json` успешно разобраны Node — ошибок нет; ключи/plural/formatting проверены pure-logic preflight (см. п. 6).
5. **P-11 pure-Ruby preflight (Ruby 3.2.9 + Python 3.10.12 + LibreOffice 7.3.7.2, Linux):**
   - CSV round-trip без BOM и с UTF-8 BOM — PASS (4 строки, 6 колонок; 431/434 байта; RU/UK/Unicode и спецсимволы сохранены);
   - minimal XLSX: 2 814 байт, 7 ZIP entries, ZIP/CRC проверены `verify_zip` и Python `zipfile.testzip()` — PASS;
   - XML-части (7 файлов) разобраны Python `ElementTree` и Ruby REXML 3.3.9 (`available=true`, `ok=true`) — PASS;
   - LibreOffice 7.3.7.2 headless открыл `probe.xlsx` без ошибки формата (exit=0): экспорт HTML содержит оба листа `Devices`/`Cables`, `DEV-001`, `CBL-001`, кириллицу RU/UK; экспорт CSV с UTF-8 фильтром содержит корректную кириллицу; Excel-фильтр по умолчанию использует иную кодировку, поэтому для CSV CLI нужен явный UTF-8 фильтр;
   - работа в SketchUp Ruby, Microsoft Excel и на целевых Windows/macOS **не проверялась**; полная production-совместимость XLSX не подтверждена.
6. **P-12 pure-logic preflight (Ruby 3.2.9, Linux):**
   - locale-валидация: `valid=true`, 0 missing/extra/placeholder/plural/type ошибок;
   - synthetic bad-catalog probe: все 4 класса ошибок обнаружены;
   - разрешение ключей: 27/27 (100%); fallback на EN и логирование missing key работают; unknown key даёт sentinel;
   - pluralization RU/UK/EN: категории/формы/тексты — PASS; formatting numbers/dates/units/area — PASS (`1 234 567,89`, `26.12.2026`, `1 500,25 мм`, `45,50 м²`; EN `1,234,567.89`, `12/26/2026`, `1,500.25 mm`, `45.50 m²`);
   - `Sketchup::Text`, HtmlDialog/CEF DOM, save/reopen и визуальный рендер **не проверялись**.
7. **P-05 pure-Ruby preflight (Ruby 3.2.9, Linux, временный каталог):**
   - `canonical_json`: независимость от порядка ключей и чувствительность к значимому полю — PASS;
   - `write_snapshot`: первичная запись PASS; сбой перед rename manifest (`fail_before_rename: true`) вернул `ok=false, stage=manifest`, старые `manifest.json` и `records_r1.json` не изменились, скрытых temp-файлов нет; retry создал revision=3 — PASS;
   - выявлено: после сбоя manifest новый `data/records_r2.json` остался orphan-файлом (не упомянут в manifest); данные не повреждены, но требуется очистка/GC в production-логике.
8. **Git/целостность:** `ElectroPro.zip` SHA-256 остался `2cc38a792dfedd67b13c3336e44ba46d67f2ce4c564c208c50632d298572a6f9`; существующие файлы не удалялись и не переписывались; новые файлы `prototype/` и `docs/validation/prototype_results/` и `docs/validation/sketchup_pro_2027_windows_check.md` не закоммичены и не добавлены в staging.

## G. Findings & Open Issues

### G.1 Findings

- **F-01 (High):** Реальные проверки SketchUp API не выполнены; нельзя утверждать, что хотя бы один скрипт прототипа работает внутри SketchUp Pro 2024+. Local syntax/preflight подтверждает только корректность синтаксиса и отдельных pure-Ruby алгоритмов.
- **F-02 (High):** Все RISK-01…RISK-20 остаются **Unverified**; Gate before Phase 1 не пройден.
- **F-03 (Medium):** P-11 показал техническую выполнимость pure-Ruby minimal OOXML+ZIP на stdlib `zlib` в локальном Ruby 3.2.9 (включая REXML 3.3.9) и открытие minimal `probe.xlsx` в LibreOffice 7.3.7.2 headless (Linux); это не подтверждает SketchUp Ruby, Microsoft Excel, Windows/macOS и production-совместимость XLSX (форматы, итоги, группировки, shared strings, стили).
- **F-04 (Medium):** P-12 pure-логика локализации прошла локальные проверки на Ruby 3.2.9, но CEF-рендеринг, `Sketchup::Text` save/reopen и визуальные шрифты в целевых ОС не проверены; `Sketchup::Text` создаётся на верхнем уровне модели как наименее рискованный вариант до реальной проверки.
- **F-05 (High):** P-09 выявил архитектурно значимый вопрос для реальной проверки: in-place изменение общего `ComponentDefinition` визуально меняет все ссылающиеся экземпляры, даже если snapshot-атрибуты экземпляра не изменяются. Это не вывод о SketchUp API, а гипотеза/ограничение, которое должно быть подтверждено фактическим запуском и учтено архитектором.
- **F-06 (Medium):** P-05 canonical JSON и P-10/P-02 chunking/thresholds остаются черновиками без численных budgets; окончательные правила и пороги должен утвердить архитектор после фактических замеров. Локальный preflight P-05 дополнительно выявил orphan-data-файл после сбоя записи manifest — требуется очистка/GC или staging-политика.
- **F-07 (Medium):** Проверка `probe.xlsx` в LibreOffice 7.3.7.2 (Linux headless) прошла, но Microsoft Excel и целевые ОС не проверены; перед выводом о совместимости обязателен ручной запуск на Windows/macOS.

### G.2 Открытые вопросы (не решались самостоятельно)

| ID | Статус | Описание | Влияние |
|---|---|---|---|
| OPEN-01 | Open / Unresolved | Семантика multi-circuit `CableCore` (Q-06 TBD): назначение жил разным цепям/соединениям | Не реализуется в прототипах; требуется решение архитектора до реализации multi-circuit cores |
| OPEN-02 | Open / Working name | `CableInstallationSection` — рабочее имя (Q-05); инфраструктура прототипов на него не завязана | Требуется подтверждение/замена имени архитектором до schema freeze/Phase 2 |
| OPEN-03 | Open / Unverified | RISK-01…RISK-20 не проверены; P-01…P-12 не выполнены в SketchUp Pro 2024+ Windows/macOS | Phase 1 blocker |
| OPEN-04 | Open / Unverified | Механизм обнаружения Undo/Redo, монотонность `revision`, независимость idempotency journal от доменного Undo, вложенные operations | P-03/P-07/P-08 |
| OPEN-05 | Open / Unverified | Atomic write/rename на Windows/macOS, Save As/unsaved model, `saved_at` через observers, `persistent_id`/`instance_path`, sync state после сбоя | P-04/P-05/P-07 |
| OPEN-06 | Open / Deferred | Численные performance/release бюджеты и chunking thresholds | P-02/P-05/P-10/P-11 → решение архитектора |
| OPEN-07 | Open / Deferred | Конкретная структура каталогов production-кода и lint/dependency rules | Phase 1 scaffolding |

## H. Blockers, Next Steps & Decision Requests

### H.1 Блокеры

- Отсутствие SketchUp Pro 2024+ на Windows и macOS (GUI, Ruby API, встроенный Ruby, CEF/HtmlDialog) в среде выполнения.
- Отсутствие реальных evidence-запусков и измерений; нельзя подтвердить/опровергнуть поведение API, лимиты, Undo/Redo, observers, файловые операции, bridge и производительность.
- Отсутствие проверки `probe.xlsx` в Microsoft Excel и LibreOffice Calc на целевых Windows/macOS (локально проверено только открытие в LibreOffice 7.3.7.2 Linux headless).

### H.2 Следующие шаги (на целевых машинах)

1. **P-01 первым:** запустить environment probe и тестовое расширение на SketchUp Pro 2024+ (включая отдельную проверку SketchUp Pro 2027 на Windows по `docs/validation/sketchup_pro_2027_windows_check.md`) Windows и macOS; зафиксировать точные версии SketchUp/Ruby/CEF/ОС/CPU.
2. **P-02, P-03 → P-04, P-05 → P-06, P-07 → P-08 → P-09 → P-12 → P-10** по `prototype/README.md` и README каждого прототипа.
3. **P-11** выполнить на обеих ОС, сохранить `probe.xlsx` и проверить его в Excel/LibreOffice с скриншотами.
4. Для каждого прототипа сохранить `result.json`, дополнительные JSON/логи/SKP/скриншоты в `docs/validation/prototype_results/evidence/<P-XX>/<timestamp>_<platform>/` и заполнить разделы Actual Results/Measurements/Findings/Status соответствующего отчёта.
5. После получения фактических данных на **обеих** платформах обновить матрицу §E (снижая Unverified только по доказательствам), согласовать с архитектором fallback/численные бюджеты и статусы Phase 0.8.
6. Не начинать Phase 1 до прохождения Gate P-01…P-12 и закрытия/явного решения по OPEN-01/OPEN-02 и критическим открытым вопросам.

### H.3 Требуемые решения архитектора

- Утверждение итоговых правил canonical JSON/hash (float, timestamps) по результатам P-05/P-10.
- Утверждение численных release/performance бюджетов и chunking thresholds по результатам P-02/P-05/P-10/P-11.
- Решение по подходу к multi-sheet XLSX (Q-23) после отчёта P-11 (pure-Ruby OOXML vs зависимость vs иной вариант).
- Решение по OPEN-01 (`CableCore`) и OPEN-02 (`CableInstallationSection`) в установленные сроки; прототипы их не затрагивают.
- Утверждение политики иммутабельных версий `ComponentDefinition`/каталога после фактических результатов P-09.

## I. Final Phase 0.8 Status

**Итоговый статус: `PHASE 0.8 — NOT COMPLETED`**

Обоснование: подготовлены harness, 12 прототипов, README и 12 отчётов; выполнены только локальные статические/preflight-проверки без SketchUp. Реальные прототипы P-01…P-12 в SketchUp Pro 2024+ на Windows и macOS не выполнялись, измерения отсутствуют, RISK-01…RISK-20 остаются Unverified. Статус `COMPLETED WITH BLOCKERS` или `COMPLETED` недопустим до фактического выполнения доступной части прототипов на целевых платформах и документирования результатов с доказательствами.
