# P-12 — Localization & Formatting Spike

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-12 |
| Area | Locale files `ru`/`uk`/`en`, validation, missing/fallback, pluralization, number/date/unit formatting, SketchUp Text annotations, HtmlDialog rendering |
| Scripts | `prototype/P-12_localization/run.rb`, `dialog.html`, `locales/{ru,uk,en}.json` |
| Instructions | `prototype/P-12_localization/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Blocked` |

## 2. Objective

Проверить загрузку и валидацию трёх JSON-файлов локализации (`ru`, `uk`, `en`), обнаружение missing/extra keys, несовпадений placeholders и отсутствующих plural-форм, English fallback с логированием, плюрализацию RU/UK/EN, locale-aware форматирование чисел/дат/единиц без внешних библиотек, сохранение RU/UK/EN текстов в `Sketchup::Text` аннотациях через save/reopen и отображение в `UI::HtmlDialog` с автоматической сверкой DOM и ручной визуальной проверкой скриншотом.

Связанные риски: **RISK-20**, **ARCH-16 (частично)**. Также зависит от результатов P-01/P-08.

Гипотеза: локализация и форматирование реализуются без внешних зависимостей; RU/UK/EN корректно отображаются в HtmlDialog и аннотациях SketchUp.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; встроенный Ruby, CEF/HtmlDialog, шрифты и системная локаль; точные версии SketchUp/Ruby/CEF/ОС.

Фактическая среда: Linux x86_64 без SketchUp Pro/CEF; Ruby SketchUp недоступен. Локально:
- установлен Ruby 3.2.9 (`2025-07-24 revision 8f611e0c46`, не SketchUp Ruby); использован для pure-logic preflight модуля без вызовов SketchUp (ранее также выполнялся на Ruby 3.0.2p107 с теми же результатами);
- Node.js v18.20.8 — проверка синтаксиса `<script>` в `dialog.html` и парсинг JSON locale-файлов.

## 4. Test Cases

1. Загрузка `locales/en.json`, `ru.json`, `uk.json`; проверка кодов строго `ru`/`uk`/`en` (не `UA`).
2. Валидация полноты: missing keys, extra keys, несовпадение placeholders, некорректные plural-формы; самопроверка валидатора на синтетически «битых» данных.
3. Разрешение 100% тестовых ключей для всех трёх locale.
4. Missing key + English fallback + логирование отсутствующего ключа; sentinel для неизвестного ключа.
5. Плюрализация RU/UK/EN на числах 0, 1, 2, 3, 4, 5, 10, 11–14, 20, 21, 22, 25, 100, 101, 111, 112, 1.5.
6. Форматирование чисел (разделители тысяч/дроби, отрицательные), дат, мм и площади для `ru`/`uk`/`en` без внешних библиотек.
7. Создание `Sketchup::Text` аннотаций RU/UK/EN, save SKP, reopen и точное сравнение строк.
8. Открытие HtmlDialog с RU/UK/EN колонками; автоматическая сверка `textContent` всех элементов; запись `display_result.json`.
9. Ручная визуальная проверка HtmlDialog и 3D-аннотаций скриншотами на Windows/macOS.

## 5. Expected Results

- 100% тестовых ключей разрешаются; missing key логируется, работает English fallback;
- валидатор обнаруживает missing/extra/placeholder/plural ошибки;
- плюрализация RU/UK/EN и форматирование чисел/дат/единиц соответствуют locale без внешних зависимостей;
- RU/UK строки проходят save/reopen в `Sketchup::Text` без искажений;
- DOM-текст HtmlDialog совпадает со всеми ожидаемыми строками; визуально нет «кракозябр»/квадратов/обрезки;
- locale-коды строго `ru`, `uk`, `en`.

## 6. Actual Results

**Целевой запуск в SketchUp Pro 2024+ не выполнялся.** `UI::HtmlDialog`, CEF-рендеринг, `Sketchup::Text`, save/reopen SKP и визуальное отображение шрифтов не проверены.

Локальный pure-logic preflight (Ruby 3.2.9, Linux, **не** SketchUp Ruby; повторено после установки системного Ruby):
- загрузка locale-файлов: `en`, `ru`, `uk` — OK; JSON-файлы валидны (также проверено Node);
- `validate_catalogs`: `valid=true`, missing=0, extra=0, placeholder mismatches=0, plural errors=0, type errors=0;
- синтетически «битые» данные: missing/extra/placeholder/plural обнаружены — все `true`;
- разрешение ключей: 27/27 (100%), unresolved=0, missing log=0;
- fallback probe: вернул английский `ElectroPro localization prototype`, missing log=1, неизвестный ключ дал sentinel `{missing:...}`;
- плюрализация: категории/непустые формы/тексты — все `true`;
- форматирование: `all_match=true`, расхождений 0; примеры: ru/uk `1 234 567,89`, `26.12.2026`, `1 500,25 мм`, `45,50 м²`; en `1,234,567.89`, `12/26/2026`, `1,500.25 mm`, `45.50 m²`.

Локально: `ruby -c prototype/P-12_localization/run.rb` (Ruby 3.2.9) — синтаксис OK; `node --check` для `dialog.html` — синтаксис OK.

## 7. Measurements

Целевые измерения CEF/UI отсутствуют. Локальный preflight (не target): 3 locale-файла, 9 ключей-листьев в EN (27 проверок разрешения с учётом RU/UK), 20 тестовых чисел на локаль, 0 расхождений pure-логики.

## 8. Evidence

Подготовленные файлы:
- `prototype/P-12_localization/run.rb`;
- `prototype/P-12_localization/dialog.html`;
- `prototype/P-12_localization/locales/{ru,uk,en}.json`;
- `prototype/P-12_localization/README.md`.

Планируемые evidence при реальном запуске:
- `docs/validation/prototype_results/evidence/P-12_localization/<timestamp>_<platform>/result.json`;
- `display_result.json`;
- `P-12_localization_annotations.skp`;
- скриншоты HtmlDialog RU/UK/EN и 3D-аннотаций;
- отдельные наборы Windows/macOS.

Фактические evidence-файлы отсутствуют из-за блокировки.

## 9. Findings

- Локальная pure-logic проверка подтверждает корректность алгоритмов валидации, plural-категорий, fallback и форматирования на Ruby 3.2.9; это не подтверждает поведение в SketchUp Ruby/CEF и отображение шрифтов.
- HTML/CSS/JS используют локальные файлы без внешних сетевых зависимостей; DOM-текст проверяется автоматически, но визуальное качество глифов и переносов требует скриншота.
- `Sketchup::Text` в прототипе создаётся через `model.entities.add_text` (верхний уровень модели), поскольку надёжность `add_text` внутри `Group#entities` требует фактической проверки; это отражено в плане проверки.
- Неизвестно, как CEF/SketchUp отобразит NBSP, `²`, кавычки и кириллицу в целевых ОС; требуется реальный запуск.

## 10. Status

**Blocked** — pure-logic preflight пройден локально, но целевой запуск в SketchUp Pro 2024+ Windows/macOS (HtmlDialog, Text annotations, save/reopen, визуальный рендер) недоступен.

## 11. Architecture Impact

Подтверждённых изменений архитектуры нет. **RISK-20** и часть **ARCH-16** остаются **Unverified** для SketchUp/CEF/ОС. Требования `localization.md` (коды `ru`/`uk`/`en`, fallback, pluralization, форматирование) не меняются; только фактические результаты могут уточнить форматтеры/шрифтовые ограничения.

## 12. Recommendation

1. Запустить `run.rb` в новой пустой модели SketchUp Pro 2024+ отдельно на Windows и macOS.
2. Сделать скриншоты HtmlDialog (RU/UK/EN) и `P-12_localization_annotations.skp` с 3D-аннотациями; проверить отсутствие искажений шрифтов.
3. Сохранить `result.json`, `display_result.json`, SKP и версии окружения (SketchUp/Ruby/CEF/ОС).
4. Зафиксировать фактические особенности форматирования/отображения; при необходимости согласовать с архитектором уточнения форматтеров без отказа от locale-кодов и fallback.
