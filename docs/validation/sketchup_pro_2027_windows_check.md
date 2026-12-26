# Проверка прототипов ElectroPro на SketchUp Pro 2027 (Windows)

Документ описывает практическую проверку Phase 0.8 (P-01…P-12) на **Windows** в **SketchUp Pro 2027**. Проверка на Windows не заменяет отдельную проверку на macOS; результаты разных платформ и версий не взаимозаменяемы. Скрипты прототипов не привязаны к номеру версии и используют Ruby API SketchUp; если установлена другая версия, замените только путь установки/плагинов и зафиксируйте фактическую версию.

> **Безопасность.** Не открывайте рабочие/пользовательские `.skp` и не устанавливайте прототип в рабочую копию плагина. Используйте отдельную тестовую машину/профиль Windows, новую пустую модель перед каждым прототипом и новый каталог для evidence. Не изменяйте ADR, Q-01…Q-25 и production-код по результатам запуска.

## 1. Подготовка

1. Скопируйте репозиторий ElectroPro на тестовый Windows-компьютер, например в `C:\Work\ElectroPro`. Нужны каталоги `prototype\` и `docs\validation\`.
2. Создайте каталог для evidence, например:
   ```powershell
   New-Item -ItemType Directory -Force -Path C:\ElectroProEvidence\Windows_2027 | Out-Null
   ```
3. Проверьте наличие файлов:
   ```powershell
   Test-Path C:\Work\ElectroPro\prototype\P-01_environment\environment_probe.rb
   Test-Path C:\Work\ElectroPro\prototype\P-12_localization\run.rb
   ```
4. Запустите **SketchUp Pro 2027** от обычного пользователя. Убедитесь, что это Pro-лицензия (меню `Help → About` или `Sketchup.is_pro?` в Ruby Console).
5. Закройте все рабочие модели. Перед **каждым** прототипом создавайте новую пустую модель: `File → New` (`Ctrl+N`).

В Ruby Console удобно заранее задать каталог evidence (используйте прямые слэши):
```ruby
ENV['ELECTROPRO_PROTO_RESULTS_DIR'] = 'C:/ElectroProEvidence/Windows_2027'
```
Иначе результаты будут записаны по умолчанию в `C:\Work\ElectroPro\docs\validation\prototype_results\evidence\...`.

## 2. Как открыть Ruby Console и зафиксировать версии

Откройте Ruby Console: `Extensions → Developer → Ruby Console` (в некоторых сборках пункт может находиться в `Window → Developer → Ruby Console`). Выполните:

```ruby
puts "SketchUp=#{Sketchup.version}"
puts "SketchUp version_number=#{Sketchup.version_number}"
puts "SketchUp is_pro=#{Sketchup.is_pro?}"
puts "Ruby=#{RUBY_DESCRIPTION}"
puts "RUBY_VERSION=#{RUBY_VERSION}"
puts "RUBY_PLATFORM=#{RUBY_PLATFORM}"
puts "host_os=#{RbConfig::CONFIG['host_os']}"
puts "CPU_ARCH=#{ENV['PROCESSOR_ARCHITECTURE']}"
puts "Model=#{Sketchup.active_model&.path.inspect} entities=#{Sketchup.active_model&.entities&.length}"
```
Ожидается `is_pro=true`; для чистой модели `entities=0`.

В PowerShell зафиксируйте версию Windows и CPU:
```powershell
Get-ComputerInfo | Select-Object WindowsProductName, WindowsVersion, OsBuildNumber, OsArchitecture
Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors
```
Версию CEF стабильный Ruby API обычно не отдаёт. Если её удалось узнать из логов/диалога/`navigator.userAgent`, задайте её до запуска P-01:
```ruby
ENV['ELECTROPRO_CEF_VERSION'] = 'укажите_фактическую_версию'
```
Если версия CEF неизвестна, оставьте запись `not-exposed-by-ruby-api`, как предусмотрено P-01.

## 3. P-01: установка тестового расширения и environment probe

### 3.1. Установка расширения P-01

Скопируйте файлы тестового расширения в пользовательский каталог Plugins. В PowerShell выполните (путь подставьте свой):
```powershell
$pluginDir = Join-Path $env:APPDATA 'SketchUp\SketchUp 2027\SketchUp\Plugins'
$src = 'C:\Work\ElectroPro\prototype\P-01_environment\extension'
$extDir = Join-Path $pluginDir 'electropro_prototype_p01'
New-Item -ItemType Directory -Force -Path $extDir | Out-Null
Copy-Item "$src\electropro_prototype_p01.rb" $pluginDir -Force
Copy-Item "$src\electropro_prototype_p01\*" $extDir -Recurse -Force
```
Если у вас другая версия SketchUp, замените `SketchUp 2027` на фактическое имя каталога.

Полностью закройте и снова запустите SketchUp.

### 3.2. Сценарии P-01

1. `Extensions → Extension Manager`: расширение `ElectroPro Prototype P-01` присутствует и включено; ошибок загрузки нет.
2. `Extensions → ElectroPro Prototype P-01 → Open P-01 test dialog`: диалог открывается.
3. Кнопка toolbar открывает/активирует тот же диалог.
4. В диалоге нажмите `Run bridge self-test`: должен появиться `Self-test passed`, Unicode RU/UK/EN передаётся без искажений.
5. Нажмите `Run self-test 5 times`: счётчики dispatch должны соответствовать `инструкции P-01_environment/README.md`.
6. Закройте и заново откройте диалог 3–5 раз, снова выполните self-test: не должно быть дублирующихся ответов/обработчиков.
7. Полностью перезапустите SketchUp и проверьте, что расширение снова загрузилось без ручных действий.
8. Сделайте скриншоты Extension Manager, меню/toolbar и диалога с RU/UK/EN текстом.
9. В Ruby Console выполните environment probe:
   ```ruby
   load 'C:/Work/ElectroPro/prototype/P-01_environment/environment_probe.rb'
   ```
10. Сохраните `environment.json`, `result.json`, скриншоты и выведенные версии. Если есть ошибки — скопируйте весь текст из Ruby Console и сделайте скриншот.

## 4. Запуск P-02…P-12

Перед каждым пунктом: `File → New` и проверить, что модель пустая (`Sketchup.active_model.entities.length == 0`). Если выбранный шаблон создаёт геометрию/масштабную фигуру, удалите её или выберите пустой шаблон. Не выполняйте несколько `load` подряд в одной модели.

| Прототип | Команда в Ruby Console | Действия/артефакты |
|---|---|---|
| P-02 Storage | `load 'C:/Work/ElectroPro/prototype/P-02_storage/run.rb'` | `result.json`, тестовый SKP; проверить ошибки типов/лимитов и метрики |
| P-03 Operations | `load 'C:/Work/ElectroPro/prototype/P-03_operations/run.rb'` | `result.json`; если `Sketchup.send_action` не выполняет Undo/Redo, зафиксировать это и при необходимости отметить ручной шаг |
| P-04 Identity | `load 'C:/Work/ElectroPro/prototype/P-04_identity/run.rb'` | `result.json`, `P-04_identity_test.skp`; затем открыть SKP, вручную скопировать/вставить `P04_Root` (`Ctrl+C`/`Ctrl+V`) и выполнить `load 'C:/Work/ElectroPro/prototype/P-04_identity/scan_duplicates.rb'` |
| P-05 Persistence | `load 'C:/Work/ElectroPro/prototype/P-05_persistence/run.rb'` | `result.json`, `.electropro/` snapshot; при возможности отдельно проверить UNC/сетевой путь и права |
| P-06 Geometry | `load 'C:/Work/ElectroPro/prototype/P-06_geometry/run.rb'` | `result.json`, тестовый SKP; зафиксировать точность и raycast |
| P-07 Geometry Rebuild / Observers | `load 'C:/Work/ElectroPro/prototype/P-07_geometry_rebuild/run.rb'` | `result.json`, `P-07_geometry_rebuild_test.skp`; затем открыть SKP, вручную выполнить Move/Erase/Rotate/Scale и Undo для сегментов, сделать скриншоты Outliner/Ruby Console |
| P-08 Bridge | `load 'C:/Work/ElectroPro/prototype/P-08_bridge/run.rb'` | дождаться в диалоге `Full suite finished; result.json written.`; сохранить `bridge.log`, `js_report_initial.json`, `js_report_reopened.json`, `result.json`, скриншот диалога |
| P-09 Components | `load 'C:/Work/ElectroPro/prototype/P-09_components/run.rb'` | `result.json`, `P-09_catalog_components.skp`, Save As SKP; вручную скопировать/вставить экземпляр и выполнить `load 'C:/Work/ElectroPro/prototype/P-09_components/scan_duplicates.rb'`; отдельно проверить Save As через меню |
| P-10 Performance | `load 'C:/Work/ElectroPro/prototype/P-10_performance/run.rb'` | полный прогон без фильтра (3 датасета, 2 повтора по умолчанию); `result.json`, SKP/JSON; может занять длительное время |
| P-11 Export | `load 'C:/Work/ElectroPro/prototype/P-11_export/run.rb'` | `result.json`, `export_probe.csv`, `export_probe_bom.csv`, `probe.xlsx`; вручную открыть `probe.xlsx` в Microsoft Excel и/или LibreOffice Calc, проверить листы `Devices`/`Cables`, кириллицу и числа, сделать скриншоты и записать предупреждения |
| P-12 Localization | `load 'C:/Work/ElectroPro/prototype/P-12_localization/run.rb'` | `result.json`, `display_result.json`, `P-12_localization_annotations.skp`; визуально проверить диалог RU/UK/EN и 3D-аннотации, сделать скриншоты |

Дополнительно:

- **P-08:** не закрывайте SketchUp и диалог до записи `result.json`. Если диалог завис/закрылся аварийно — зафиксируйте это как результат с логом и скриншотом.
- **P-11:** не устанавливайте gem для «улучшения» результата. Прототип только проверяет доступность библиотек. Зафиксируйте фактическую доступность `csv`, `zlib`, `rexml/document` и сторонних библиотек в `result.json`. Открытие `probe.xlsx` в Excel/LibreOffice обязательно для вывода о совместимости; автоматическая ZIP/XML-проверка её не заменяет.
- **P-12:** DOM-проверка текста автоматическая, но визуальное качество шрифтов/глифов и переносов подтверждается только скриншотом. Проверьте отсутствие «кракозябр», квадратов и обрезки.
- **P-07/P-04/P-09:** ручные действия выполняйте только на тестовых SKP, созданных прототипами в evidence-каталоге.
- В каждом `result.json` проверьте `summary.checks_total`, `checks_passed`, `checks_failed` и массив `checks` с ошибками. Не игнорируйте failed checks и не «подгоняйте» ожидания.

## 5. Сбор и проверка evidence

После каждого прототипа сохраняйте весь каталог запуска:
`C:\ElectroProEvidence\Windows_2027\<P-XX>_.../<timestamp>_platform>\`.

Минимальный комплект:
- `result.json` каждого прототипа;
- `environment.json` и скриншоты P-01;
- тестовые SKP/JSON/CSV/XLSX, `.electropro` snapshot, `bridge.log`, `js_report_*.json`, `display_result.json`;
- скриншоты ручных проверок (P-07 native tools/Outliner, P-08 диалог, P-11 Excel/LibreOffice, P-12 диалог/аннотации);
- версии SketchUp Pro 2027, встроенного Ruby, CEF (если известна), Windows, CPU, Excel/LibreOffice.

Сводка по `result.json` в PowerShell:
```powershell
Get-ChildItem -Path C:\ElectroProEvidence\Windows_2027 -Recurse -Filter result.json |
  ForEach-Object {
    $j = Get-Content $_.FullName -Raw | ConvertFrom-Json
    [pscustomobject]@{
      Prototype = $j.prototype_id
      Total     = $j.summary.checks_total
      Passed    = $j.summary.checks_passed
      Failed    = $j.summary.checks_failed
      Path      = $_.FullName
    }
  } | Format-Table -AutoSize
```
Если скрипт упал до создания `result.json`, запишите полный вывод Ruby Console, версию окружения, шаг и точную ошибку — это тоже результат проверки.

## 6. Что делать с результатами

1. Перенесите evidence-каталог в репозиторий (например, `docs/validation/prototype_results/evidence/Windows_2027/`) или приложите архивом к задаче. Для передачи одним файлом:
   ```powershell
   Compress-Archive -Path C:\ElectroProEvidence\Windows_2027\* `
     -DestinationPath C:\ElectroProEvidence\ElectroPro_Windows_2027_evidence.zip -Force
   ```
2. Обновите **только по фактическим данным** в каждом `docs/validation/prototype_results/P-XX_*.md` разделы:
   - `6. Actual Results`, `7. Measurements`, `8. Evidence`, `10. Status`, `11. Architecture Impact`, `12. Recommendation`.
3. Статусы отчётов:
   - `Verified` — только если все проверки и обязательные ручные шаги выполнены на целевой платформе Windows и прошли;
   - `Partially Verified` — если часть проверок прошла, а часть ограничена/не выполнена;
   - `Failed` — если проверка выявила несоответствие;
   - `Blocked` / `Not Executed` — если запуск невозможен.
4. В `docs/validation/phase_0_8_validation_report.md` обновите строки матрицы `RISK-01…RISK-20` **только для Windows**, укажите фактические `Result`, `Evidence` и `Status`. Строки macOS остаются отдельными и не подтверждаются результатом Windows. Также обновите разделы D, F, G, H, I.
5. Не изменяйте ADR-015…ADR-018, Q-01…Q-25 и утверждённые спецификации. Возникшие ограничения API и противоречия оформите как findings/open issues с доказательствами и вариантами для архитектора.
6. Итоговый статус Phase 0.8 не может быть `COMPLETED` без обязательной проверки обеих платформ и закрытия критических рисков; при наличии подтверждённых блокеров используйте статус по правилам сводного отчёта.

## 7. Типовые проблемы

- **`assert_blank_model!` отказал** — модель не пустая. Выполните `File → New` и закройте/не открывайте рабочие SKP.
- **`load` не находит файл** — проверьте абсолютный путь и используйте прямые слэши `/` или экранируйте `\` в Ruby-строке.
- **Расширение P-01 не появилось** — проверьте, что файлы лежат в `%APPDATA%\SketchUp\<версия>\SketchUp\Plugins\` и что после копирования был полный перезапуск SketchUp; проверьте ошибки в Ruby Console при старте.
- **Ошибка `Sketchup.open_file` / Undo / HtmlDialog** — зафиксируйте точное сообщение и версию SketchUp, не обходите проверку подменой кода; это фактический результат для отчёта.
- **Excel ругается на `probe.xlsx`** — сохраните скриншот/текст предупреждения и версию Excel/LibreOffice; не скрывайте проблему.
- **Кракозябры в консоли/файлах** — проверьте `Encoding.default_external` и `Encoding.default_internal`; прототипы пишут файлы в UTF-8, но отображение консоли Windows зависит от версии SketchUp/шрифта. Зафиксируйте фактические значения.

## 8. Повторный прогон после исправления дефектов прототипов (Windows, SketchUp Pro 2027)

Первый прогон Windows 2027 сохранён как исторический: `C:\ElectroProEvidence\Windows_2027` и `ElectroPro_Windows_2027_evidence.zip`. **Не перезаписывайте его.** Повторный прогон выполняется в новый каталог evidence, например `Windows_2027_run2`.

Перед повторным прогоном в коде прототипов исправлены дефекты самого harness (не архитектура/ADR):
- P-01: `p01_report_acked` теперь возвращает `request_id`, поэтому JS self-test не уходит в timeout;
- P-02: запись в `AttributeDictionary` исправлена на `dict[key] = value` (в API нет `AttributeDictionary#set_attribute`), добавлен вывод `result.json` при fatal error;
- P-03/P-04/P-07: Undo/Redo переведены на синхронные `Sketchup.undo` / `Sketchup.redo` с fallback на `send_action`; observer callbacks определяются через duck typing (абстрактные классы SketchUp не отдают callbacks через `instance_methods`);
- P-04: `instance_path` строится по именам групп, исправлен duplicate detector, добавлена диагностика Save As/reopen;
- P-05: permission probe теперь проверяет read-only файл и честно фиксирует платформенное поведение; failed manifest удаляет orphan data-файл;
- P-06: лучи raycast направлены на целевые поверхности без перекрытия, ошибки размещения не обрывают прогон;
- P-08: `bridge.delayed_echo` возвращает `payload_index`, проверка 10 in-flight запросов становится корректной;
- P-09: проверка атрибутов Definition без `AttributeDictionary#key?`;
- P-10: ошибки датасета/сохранения фиксируются в `result.json` и не приводят к потере всего результата;
- P-12: сравнение текстов аннотаций после save/reopen и диагностика;
- общий helper reopen: перед `Sketchup.open_file` закрывается текущая модель (`model.close(true)`) и используется версионная сигнатура `open_file` (в SketchUp 2026+ с `with_status: true, show_version_warning_dialog: false`), чтобы не открывать повторно уже активный файл и не оставлять лишние вкладки в MDI SketchUp 2027; проверяется непустой SKP (0 байт = ошибка).

### 8.1. Обновление файлов на Windows

1. Скопируйте обновлённые каталоги `prototype\` и `docs\validation\` из репозитория в `C:\Work\ElectroPro` (старые evidence-файлы не удаляйте).
2. Переустановите тестовое расширение P-01 (обязательно, иначе self-test снова уйдёт в timeout):
   ```powershell
   $pluginDir = Join-Path $env:APPDATA 'SketchUp\SketchUp 2027\SketchUp\Plugins'
   $src = 'C:\Work\ElectroPro\prototype\P-01_environment\extension'
   $extDir = Join-Path $pluginDir 'electropro_prototype_p01'
   New-Item -ItemType Directory -Force -Path $extDir | Out-Null
   Copy-Item "$src\electropro_prototype_p01.rb" $pluginDir -Force
   Copy-Item "$src\electropro_prototype_p01\*" $extDir -Recurse -Force
   ```
3. Полностью закройте и запустите SketchUp Pro 2027 заново.
4. Создайте новый каталог evidence:
   ```powershell
   New-Item -ItemType Directory -Force -Path C:\ElectroProEvidence\Windows_2027_run2 | Out-Null
   ```
5. В Ruby Console задайте **новый** корень evidence:
   ```ruby
   ENV['ELECTROPRO_PROTO_RESULTS_DIR'] = 'C:/ElectroProEvidence/Windows_2027_run2'
   ```
6. Для P-01 заново пройдите шаги 3.2 (Extension Manager, меню/toolbar, `Run bridge self-test`, `Run self-test 5 times`, закрытие/открытие диалога, перезапуск), затем выполните `environment_probe.rb`. Должен появиться `Self-test passed` и JSON report с `result: passed` без timeout. Сохраните скриншоты и текст консоли.

### 8.2. Команды повторного запуска P-02…P-12

Перед **каждым** прототипом: `File → New` и убедитесь, что модель пустая (`Sketchup.active_model.entities.length == 0`). Не запускайте несколько `load` подряд в одной модели; прототипы P-04/P-09/P-10/P-12 сами закрывают текущую модель перед reopen — не открывайте вручную их промежуточные SKP во время прогона.

```ruby
# P-02 Storage
load 'C:/Work/ElectroPro/prototype/P-02_storage/run.rb'
```
```ruby
# P-03 Operations (новая пустая модель)
load 'C:/Work/ElectroPro/prototype/P-03_operations/run.rb'
```
```ruby
# P-04 Identity (новая пустая модель)
load 'C:/Work/ElectroPro/prototype/P-04_identity/run.rb'
# затем вручную: открыть P-04_identity_test.skp из нового run-каталога (свежая вкладка),
# скопировать/вставить P04_Root и выполнить scan_duplicates.rb
```
```ruby
# P-05 Persistence (новая пустая модель)
load 'C:/Work/ElectroPro/prototype/P-05_persistence/run.rb'
```
```ruby
# P-06 Geometry (новая пустая модель)
load 'C:/Work/ElectroPro/prototype/P-06_geometry/run.rb'
```
```ruby
# P-07 Geometry Rebuild / Observers (новая пустая модель)
load 'C:/Work/ElectroPro/prototype/P-07_geometry_rebuild/run.rb'
# затем ручные native tools Move/Erase/Rotate/Scale + Undo на тестовом SKP
```
```ruby
# P-08 Bridge (новая пустая модель; дождаться финального JS report)
load 'C:/Work/ElectroPro/prototype/P-08_bridge/run.rb'
```
```ruby
# P-09 Components (новая пустая модель)
load 'C:/Work/ElectroPro/prototype/P-09_components/run.rb'
# затем вручную: открыть P-09_catalog_components.skp или ..._save_as.skp из нового run-каталога
# (свежая вкладка, без автоматического clone из прогона), скопировать/вставить экземпляр и выполнить scan_duplicates.rb
```
```ruby
# P-12 Localization (новая пустая модель; дождаться DOM report)
load 'C:/Work/ElectroPro/prototype/P-12_localization/run.rb'
```
```ruby
# P-10 Performance (новая пустая модель; может занять длительное время)
load 'C:/Work/ElectroPro/prototype/P-10_performance/run.rb'
```
```ruby
# P-11 Export (новая пустая модель; затем открыть probe.xlsx в Excel/LibreOffice)
load 'C:/Work/ElectroPro/prototype/P-11_export/run.rb'
```

Примечания:
- P-10 запускайте последним и не закрывайте SketchUp до появления `P-10 performance results written to ...`; при длительном выполнении дождитесь завершения/ошибки, не прерывайте, чтобы получить `result.json`.
- Для P-02 на 5 MB строк и P-10 на больших датасетах возможны длительные операции; это часть замеров.
- Если в `result.json` есть `fatal_error`, это не скрывается: сохраните `result.json`, полный вывод Ruby Console и скриншот.

### 8.3. Новый evidence ZIP

После завершения всех 12 прототипов и ручных проверок (P-01 скриншоты, P-07 native tools, P-09/P-04 copy/paste scan, P-11 Excel/LibreOffice, P-12 UI/аннотации, P-08 диалог):
```powershell
Get-ChildItem -Path C:\ElectroProEvidence\Windows_2027_run2 -Recurse -Filter result.json |
  ForEach-Object {
    $j = Get-Content $_.FullName -Raw | ConvertFrom-Json
    [pscustomobject]@{
      Prototype = $j.prototype_id
      Total     = $j.summary.checks_total
      Passed    = $j.summary.checks_passed
      Failed    = $j.summary.checks_failed
      Path      = $_.FullName
    }
  } | Format-Table -AutoSize

Compress-Archive -Path C:\ElectroProEvidence\Windows_2027_run2\* `
  -DestinationPath C:\ElectroProEvidence\ElectroPro_Windows_2027_run2_evidence.zip -Force
```
Ожидается наличие `result.json` для всех 12 прототипов и `fatal_error` отсутствует; failed checks допускаются только как задокументированный фактический результат API, а не как скрытая ошибка. Пришлите новый ZIP и вывод таблицы/консоли для обновления отчётов и матрицы RISK.

### 8.4. Минимальный повторный прогон после анализа `Windows_2027_run2`

В `Windows_2027_run2` не запускался P-12; в P-02 выявлено неподдерживаемое хранение Hash, в P-04 ошибка диагностики после Undo, в P-06 ошибка `Vector3d#*` с `Length`. Эти дефекты прототипов исправлены. Переустанавливать P-01 не нужно. Запустите только 4 прототипа в новый каталог `Windows_2027_run3`:

```ruby
ENV['ELECTROPRO_PROTO_RESULTS_DIR'] = 'C:/ElectroProEvidence/Windows_2027_run3'
```
Перед каждым пунктом — новая пустая модель (`File → New`):

```ruby
# P-02 Storage (Hash будет записан как неподдерживаемый тип, остальные типы проверяются)
load 'C:/Work/ElectroPro/prototype/P-02_storage/run.rb'
```
```ruby
# P-04 Identity
load 'C:/Work/ElectroPro/prototype/P-04_identity/run.rb'
```
```ruby
# P-06 Geometry
load 'C:/Work/ElectroPro/prototype/P-06_geometry/run.rb'
```
```ruby
# P-12 Localization (в run2 отсутствовал; дождаться DOM report в result.json)
load 'C:/Work/ElectroPro/prototype/P-12_localization/run.rb'
```
Для ручной проверки P-04: откройте свежий `P-04_identity_test.skp` из `Windows_2027_run3`, скопируйте/вставьте `P04_Root`, затем в Ruby Console выполните именно `load`, а не строку пути:
```ruby
load 'C:/Work/ElectroPro/prototype/P-04_identity/scan_duplicates.rb'
```
Соберите `C:\ElectroProEvidence\Windows_2027_run3` в `ElectroPro_Windows_2027_run3_evidence.zip` и пришлите вместе с выводом консоли. После этого будут обновлены все 12 отчётов, матрица RISK и итоговый отчёт Phase 0.8.

### 8.5. Минимальный повторный прогон после анализа `Windows_2027_run3`

В run3 P-02 (8/8) и P-12 (9/9, плюс подтверждённые скриншотом RU/UK/EN глифы и DOM 42/42) прошли полностью. В P-04 duplicate-probe создавал новую группу в операции и группа исчезала после commit; проверка переведена на дублирование UUID-атрибута существующей сущности с восстановлением атрибута. В P-06 `Vector3d#*` в SketchUp — это векторное произведение, а не скалярное; смещение теперь вычисляется явно через `Geom::Vector3d.new(...)`.

Нужен только один короткий прогон двух прототипов в новый каталог `Windows_2027_run4`:

```ruby
ENV['ELECTROPRO_PROTO_RESULTS_DIR'] = 'C:/ElectroProEvidence/Windows_2027_run4'
```
Перед каждым — новая пустая модель (`File → New`):
```ruby
load 'C:/Work/ElectroPro/prototype/P-04_identity/run.rb'
```
```ruby
load 'C:/Work/ElectroPro/prototype/P-06_geometry/run.rb'
```
Для ручной проверки P-04 откройте `P-04_identity_test.skp` из `Windows_2027_run4`, в окне модели (Outliner/Entities) выделите и скопируйте/вставьте группу `P04_Root` (`Ctrl+C`, `Ctrl+V`), затем выполните:
```ruby
load 'C:/Work/ElectroPro/prototype/P-04_identity/scan_duplicates.rb'
```
Снимите `Windows_2027_run4` в `ElectroPro_Windows_2027_run4_evidence.zip`.
