# P-01 — Environment & Extension Loading

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-01 |
| Area | Environment, stdlib, extension loading, HtmlDialog |
| Scripts | `prototype/P-01_environment/environment_probe.rb`, `prototype/P-01_environment/extension/electropro_prototype_p01.rb`, `prototype/P-01_environment/extension/electropro_prototype_p01/main.rb`, `dialog.html`, `icon.png` |
| Instructions | `prototype/P-01_environment/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Partially Verified` |

## 2. Objective

Зафиксировать целевую среду SketchUp Pro 2024+ на Windows и macOS, проверить доступность обязательных stdlib (`json`, `digest`, `fileutils`, `tempfile`, `csv`, `set`, `time`, `zlib`, `rbconfig`), загрузку минимального `SketchupExtension` без production-классов, регистрацию меню/toolbar, открытие `UI::HtmlDialog` и двусторонний Unicode-обмен Ruby ↔ JavaScript.

Связанные риски: **RISK-18**, **RISK-20 (частично)**.

Гипотеза: в целевом окружении доступны необходимые stdlib, расширение загружается после перезапуска SketchUp, `UI::HtmlDialog` работает и отображает RU/UK/EN текст без искажений.

## 3. Environment

Целевые платформы (обязательны обе):
- SketchUp Pro 2024 (минимум) и актуальная поддерживаемая версия;
- Windows и macOS отдельно;
- фиксировать точные версии SketchUp, встроенного Ruby, CEF, ОС и архитектуру CPU.

Фактическая среда выполнения отчёта:
- Linux x86_64 (Ubuntu-среда агента), **SketchUp Pro отсутствует**, GUI-сессия SketchUp и CEF недоступны;
- Ruby не был в PATH; для локальной статической проверки синтаксиса и pure-Ruby логики использовался извлечённый Ruby 3.0.2p107 из системных пакетов Ubuntu (`/tmp/opencode/ruby_pkgs/root`), **не** встроенный Ruby SketchUp;
- Node.js v18.20.8 и Python 3.10.12 использованы только для проверки JS/JSON/pure-файлов.

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

## 4. Test Cases

1. Загрузка расширения `ElectroPro Prototype P-01` через Extension Manager после полного перезапуска SketchUp.
2. Открытие диалога через меню `Extensions → ElectroPro Prototype P-01 → Open P-01 test dialog`.
3. Открытие/фокус диалога через toolbar.
4. Ruby → JS и JS → Ruby self-test с Unicode payload (RU/UK/EN/спецсимволы).
5. Повторный self-test 5 раз; проверка роста счётчика dispatch/handler registration.
6. Закрытие и повторное открытие диалога 3–5 раз без дублирования обработчиков.
7. Повторный запуск SketchUp и автоматическая загрузка расширения.
8. `environment_probe.rb`: фиксация версий, доступности stdlib и API, записи в пользовательский temp-каталог, прав каталога расширения без записи в него.
9. Отдельное повторение всех шагов на Windows и macOS.

## 5. Expected Results

- Расширение загружается без ошибок при старте и после перезапуска;
- меню и toolbar открывают тот же диалог;
- `HtmlDialog` открывается, закрывается и переоткрывается без дублирования callback-обработчиков;
- Unicode RU/UK/EN передаётся без искажений;
- `environment.json` содержит точные версии SketchUp/Ruby/CEF/ОС/CPU и результаты probe;
- core stdlib доступны, временный каталог пользователя доступен для записи, запись в каталог расширения не предполагается.

## 6. Actual Results

**Windows 2027 (run2, `Windows_2027_run2`):**
- `environment_probe.rb`: 3/3 checks PASS; `environment.json` и `result.json` записаны (2026-12-26T20:51:17Z).
- Среда: SketchUp Pro `27.0.267` (`version_number=2700000267`, `is_pro=true`), Ruby `3.4.9` patchlevel 82 (`+PRISM [x64-mswin64_140]`), `RUBY_PLATFORM=x64-mswin64_140`, ОС `Windows mswin64_140`, arch `x64`; CEF UA `Chrome/149.0.7827.156` (получен из P-12/P-08 HtmlDialog, Ruby API CEF-версию не отдаёт).
- stdlib доступны: `json`, `digest`, `fileutils`, `tempfile`, `csv`, `set`, `time`, `zlib`, `rbconfig`.
- API present: `register_extension`, `open_file`, `send_action`, `html_dialog`, `start/commit/abort_operation`, `model.save`, `model.guid`, `find_entity_by_persistent_id`, `model.raytest`, `definitions.purge_unused`.
- Расширение P-01 загружено после переустановки; в логе `Windows_2027_run2.txt` зафиксированы **6 успешных** JS self-test reports (`result: passed`, `dispatch_delta: 2`, `handler_registration_count: 1`, RU/UK/EN/SketchUp/Ruby/UA) без timeout. Первый запуск run1 имел дефект ack (`request_id` отсутствовал), исправлен и перепроверен в run2.

**Не подтверждено evidence:** скриншоты Extension Manager, меню/toolbar, диалога P-01 и отдельный протокол закрытия/повторного открытия диалога 3–5 раз и полного перезапуска SketchUp с повторным запуском self-test не приложены к архиву. Поэтому статус — `Partially Verified`.

## 7. Measurements

- SketchUp Pro `27.0.267`; Ruby `3.4.9` (`+PRISM [x64-mswin64_140]`, patchlevel 82); CEF UA Chrome `149.0.7827.156`; Windows `mswin64_140` / x64.
- Время/параметры self-test не являются performance-замером; зафиксированы только факт успешного обмена и счётчики dispatch/handler (`2`/`1` на self-test).
- Точная сборка/версия Windows и модель CPU в `environment.json` не сохранены (Ruby API отдал только `mswin64_140`/`x64`); это ограничение evidence.

## 8. Evidence

- Архив: `ElectroPro_Windows_2027_run2_evidence.zip` (получен от пользователя).
- `P-01_environment/20261226T205117Z_x64-mswin64_140/{environment.json,result.json}`.
- Консольный лог `Windows_2027_run2.txt` с 6 строками `[ElectroPro P-01] JS report ... "result":"passed"`.
- Инструкция: `docs/validation/sketchup_pro_2027_windows_check.md` (разделы 3, 8, 8.5).
- Скриншоты P-01 в evidence-архиве отсутствуют.

## 9. Findings

- В SketchUp Pro 2027 на Windows расширение загружается, `UI::HtmlDialog` и двунаправленный Unicode-обмен Ruby ↔ JS работают; timeout в run1 был вызван дефектом прототипа (`p01_report_acked` без `request_id`), а не API.
- `Sketchup::Model#open_file` в 2027 MDI: обычный вызов без закрытия текущей вкладки/устаревшая сигнатура давали `false`/0-байтные Save As; версионная сигнатура `open_file(path, with_status: true, show_version_warning_dialog: false)` после `model.close(true)` стабильно возвращает `LOAD_STATUS_SUCCESS` (0) и корректно открывает файл (подтверждено P-02/P-04/P-06/P-09/P-10/P-12).
- CEF-версия недоступна через стабильный Ruby API; фиксировать её нужно вручную/через `navigator.userAgent` (в P-08/P-12 зафиксировано `Chrome/149.0.7827.156`).
- `Sketchup.register_extension` и `SketchupExtension` доступны; production-классов в прототипе нет.
- macOS, скриншоты UI и полный цикл перезапуска не проверены.

## 10. Status

**Partially Verified (Windows 2027)** — `environment_probe` 3/3 PASS и self-test 6/6 passed по логу; визуальные/UI/restart-шаги и macOS не подтверждены evidence. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

Подтвержденных архитектурных изменений нет. Для Windows 2027 подтверждены доступность stdlib и базового HtmlDialog/Ruby-обмена; `RISK-18` и `RISK-20` на Windows закрыты частично/с ограничениями, на macOS остаются **Unverified**. Политику хранения/локализации не менять до решения по visual/manual и macOS.

## 12. Recommendation

1. Дособрать скриншоты P-01 (Extension Manager, меню/toolbar, диалог с RU/UK/EN, Ruby Console) и зафиксировать полный перезапуск SketchUp с self-test.
2. Повторить P-01 на macOS с отдельным evidence-набором и зафиксировать CEF/версию ОС/CPU.
3. Не считать `Verified` для packaging до подтверждения visual/restart-шагов на обеих платформах.
