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
| Report status | `Blocked` |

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

Реальный запуск в SketchUp **не выполнялся**: в среде нет SketchUp Pro 2024+ на Windows/macOS, нет SketchUp GUI/CEF и встроенного Ruby. Ни один из шагов 1–9 не подтверждён на целевой платформе.

Локальные статические проверки (не являются проверкой SketchUp API):
- `ruby3.0 -c` для `environment_probe.rb`, `extension/electropro_prototype_p01.rb`, `extension/electropro_prototype_p01/main.rb` — синтаксис OK;
- `node --check` для извлечённого `<script>` из `dialog.html` — синтаксис OK;
- `icon.png` и `dialog.html` присутствуют в каталоге расширения.

## 7. Measurements

Измерения SketchUp, Ruby runtime, CEF, загрузки расширения и payload на целевых платформах **не получены**. Численные выводы и performance-бюджеты не устанавливаются.

Статические артефакты: см. список файлов в разделе Evidence; локально проверен только синтаксис.

## 8. Evidence

Подготовленные артефакты:
- `prototype/P-01_environment/environment_probe.rb`;
- `prototype/P-01_environment/extension/electropro_prototype_p01.rb`;
- `prototype/P-01_environment/extension/electropro_prototype_p01/{main.rb,dialog.html,icon.png}`;
- `prototype/P-01_environment/README.md`.

Планируемые evidence при реальном запуске:
- `docs/validation/prototype_results/evidence/P-01_environment/<timestamp>_<platform>/environment.json`;
- `docs/validation/prototype_results/evidence/P-01_environment/<timestamp>_<platform>/result.json`;
- скриншоты Extension Manager, меню/toolbar, открытого HtmlDialog с RU/UK/EN текстом и Ruby Console;
- отдельные наборы для Windows и macOS.

Фактически реальные evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Подготовлен минимальный изолированный harness для проверки окружения и загрузки расширения; production-классов ElectroPro нет.
- Проверка CEF-версии ограничена: стабильного Ruby API для получения версии CEF нет, предусмотрена ручная фиксация через `ELECTROPRO_CEF_VERSION`; это надо подтвердить на реальной машине.
- Фактическое поведение `UI::HtmlDialog`, Extension Manager и повторной регистрации callback остаётся **непроверенным** до запуска на Windows/macOS.
- Наличие stdlib в SketchUp Ruby не подтверждено; локальный Ruby 3.0.2 не доказывает состав встроенного Ruby SketchUp.

## 10. Status

**Blocked** — скрипты и инструкция подготовлены, но целевая среда SketchUp Pro 2024+ (Windows/macOS) недоступна; реальные результаты отсутствуют.

## 11. Architecture Impact

Подтверждённых архитектурных изменений нет. Риски **RISK-18** и **RISK-20 (частично)** остаются **Unverified**. Нельзя менять ADR или начинать Phase 1 на основании статической подготовки.

## 12. Recommendation

1. Выполнить шаги `prototype/P-01_environment/README.md` на SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Сохранить `environment.json`, `result.json`, скриншоты и точные версии SketchUp/Ruby/CEF/ОС/CPU в указанный evidence-каталог.
3. Отдельно зафиксировать результат загрузки расширения после полного перезапуска и поведение при повторном закрытии/открытии диалога.
4. Вернуться к оценке RISK-18/RISK-20 и Phase 1 readiness только после получения фактических результатов на обеих платформах.
