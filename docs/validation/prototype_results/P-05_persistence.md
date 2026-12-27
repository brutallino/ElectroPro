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
| Report status | `Partially Verified` |

## 2. Objective

Проверить формирование JSON snapshot и canonical hash, запись sidecar `.electropro/` (manifest + доменные файлы), атомарную последовательность temp → validation → rename с сохранением старого snapshot при сбое, повтор экспорта и sync state, а также политики для unsaved model, Save As, кириллических путей, прав доступа и внешних файловых операций вне SketchUp Operation.

Связанные риски: **RISK-11**, **RISK-12**, **RISK-13**, **RISK-17 (частично)**.

Гипотеза: можно надёжно формировать канонический snapshot, атомарно писать файлы и восстанавливать sync-состояние без порчи существующего snapshot при сбое.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; для путей: локальная ФС, кириллица/Unicode, UNC/сетевой путь (Windows), права доступа, Save As и unsaved-модель.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально установлен Ruby 3.2.9 (не SketchUp Ruby); выполнены проверка синтаксиса `prototype/P-05_persistence/run.rb` и pure-Ruby preflight функций `canonical_json`, `write_snapshot`, `atomic_write` на временном каталоге вне репозитория (SketchUp-модель и целевые ОС не использовались).

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run2, `Windows_2027_run2`, 2026-12-26T20:59:19Z): 10/10 checks PASS; локальный preflight (Ruby 3.2.9) также PASS.**

- Unsaved model: `model.path` пуст, `sidecar_root=nil`; политика «никакого sidecar для несохранённой модели» подтверждена.
- Canonical JSON hash: независимость от порядка ключей и чувствительность к изменению поля — PASS; SHA-256 `c9ff512b7e08a6ff00ab0968261a95ad7cc79fb7d446090fa14dd16880ca7384` для 10 000 записей.
- Первичный snapshot: `manifest.json` + `data/records_r1.json` созданы и валидны.
- Обязательный сбой перед rename manifest (`fail_before_rename: true`): `ok=false, stage=manifest`; старые `manifest.json` и `records_r1.json` не изменились; новый `data/records_r2.json` **удалён** (`cleanup_on_failure.removed=true`), orphan отсутствует; retry создал `records_r3.json`, manifest revision=3, sync state `SYNCED`.
- Replace существующего destination: atomic temp→rename перезаписывает файл (на NTFS Windows) — PASS; temp-файлы не остаются.
- Кириллический/Unicode путь `Кириллица_проект_Її_测试/manifest.json`: запись/чтение UTF-8 — PASS.
- Permission probe: read-only файл (`chmod 0444`): прямой `File.open('w')` получил `Errno::EACCES: Permission denied`; atomic rename поверх read-only файла **успешно заменил** содержимое (`ok=true`, `final_content={"replacement":true}`), т.е. read-only не защищает от atomic replace на Windows; поведение зафиксировано.
- Файловые операции вне SketchUp Operation: sidecar-запись и manifest сохранились после `Sketchup.undo`; модельный атрибут операции откатился (`inside_operation` → `nil`) — PASS.
- Sync-state после симулированного перезапуска: `SYNCED`, history `SYNCED → SKP_DIRTY → EXPORTING → SYNC_ERROR → EXPORTING → SYNCED`, revision=3.

## 7. Measurements

- JSON 10 000 записей: 1 361 797 байт; generate 0.0101 с; parse 0.0106 с; canonical hash 0.1509 с.
- Save `Test_Project.skp` 332 333 байт за 0.159 с.
- Permission probe: direct write blocked (`EACCES`), atomic replace succeeded (NTFS).
- Локальный preflight Ruby 3.2.9: cleanup orphan подтверждён (`r2` удалён, r1/manifest неизменны, retry r3).

## 8. Evidence

- `ElectroPro_Windows_2027_run2_evidence.zip`:
  - `P-05_persistence/20261226T205919Z_x64-mswin64_140/result.json` (10/10 PASS, observations, measurements);
  - `.../project_a/Test_Project.skp`, `.electropro/{manifest.json,data/records_r1.json,data/records_r3.json,replace_probe.json,sidecar_after_op.json,sync_state_probe.json}`;
  - `.../readonly_file_probe.json`;
  - `.../Кириллица_проект_Її_测试/manifest.json`.
- Локальный preflight P-05 на Ruby 3.2.9 (Linux) подтвердил cleanup-on-failure; не является SketchUp/Windows результатом.

## 9. Findings

- Локальный и Windows-прогоны подтверждают атомарную схему temp→validate→rename и очистку orphan data-файла при сбое manifest; старый snapshot не повреждается, retry достигает `SYNCED`.
- На Windows 2027 `File.rename`/atomic replace заменяет read-only файл, если у процесса есть права на директорию; `chmod`-read-only не является защитой от atomic replace. Для production нужен явный контроль прав/политики overwrite.
- Кириллица/Unicode в пути работает; UTF-8 JSON стабилен.
- `File.rename` при существующем destination на NTFS Windows работает; на macOS это ещё не проверено.
- **Не выполнены вручную:** UNC/сетевой путь (`ELECTROPRO_P05_UNC_PATH`), полный перезапуск SketchUp с чтением `.electropro`, проверка macOS/прав/macOS sandbox. Поэтому `Partially Verified`.
- `saved_at`/save observers и `model.path` при Save As не проверялись в этом прототипе (RISK-17).

## 10. Status

**Partially Verified (Windows 2027)** — 10/10 автоматических проверок PASS, но ручные UNC/полный restart и macOS не выполнены. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-11`/`RISK-12` на Windows 2027 подтверждены в локальной NTFS-области (atomic temp→rename, cleanup, Cyrillic, unsaved policy); `RISK-13` подтверждён по JSON performance; `RISK-11` остаётся частично из-за UNC/macOS. `storage_spec.md` не менялся; canonical rules и overwrite-политика требуют утверждения архитектора (OPEN-05/OPEN-06).

## 12. Recommendation

1. Выполнить ручные P-05 проверки: UNC/сетевой путь Windows (`ELECTROPRO_P05_UNC_PATH`), полный перезапуск SketchUp с тем же проектом, macOS права/кириллица/rename.
2. Учесть в политике overwrite, что atomic rename на Windows может заменять read-only файл при наличии прав на директорию.
3. Утвердить canonical JSON/SHA-256 правила и chunking/size thresholds; добавить тест `saved_at`/save observers в отдельном прототипе.
