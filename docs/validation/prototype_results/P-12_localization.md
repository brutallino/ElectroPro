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
| Report status | `Verified` |

## 2. Objective

Проверить загрузку и валидацию трёх JSON-файлов локализации (`ru`, `uk`, `en`), обнаружение missing/extra keys, несовпадений placeholders и отсутствующих plural-форм, English fallback с логированием, плюрализацию RU/UK/EN, locale-aware форматирование чисел/дат/единиц без внешних библиотек, сохранение RU/UK/EN текстов в `Sketchup::Text` аннотациях через save/reopen и отображение в `UI::HtmlDialog` с автоматической сверкой DOM и ручной визуальной проверкой скриншотом.

Связанные риски: **RISK-20**, **ARCH-16 (частично)**. Также зависит от результатов P-01/P-08.

Гипотеза: локализация и форматирование реализуются без внешних зависимостей; RU/UK/EN корректно отображаются в HtmlDialog и аннотациях SketchUp.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; встроенный Ruby, CEF/HtmlDialog, шрифты и системная локаль; точные версии SketchUp/Ruby/CEF/ОС.

Фактическая среда: Linux x86_64 без SketchUp Pro/CEF; Ruby SketchUp недоступен. Локально:
- установлен Ruby 3.2.9 (`2025-07-24 revision 8f611e0c46`, не SketchUp Ruby); использован для pure-logic preflight модуля без вызовов SketchUp (ранее также выполнялся на Ruby 3.0.2p107 с теми же результатами);
- Node.js v18.20.8 — проверка синтаксиса `<script>` в `dialog.html` и парсинг JSON locale-файлов.

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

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

**Windows 2027 (run3, `Windows_2027_run3`, 2026-12-26T21:21:35Z): 9/9 checks PASS; визуальная проверка скриншотом PASS.**

- Locale-файлы `ru`, `uk`, `en` загружаются; `UA` не используется; коды строго `ru`/`uk`/`en`.
- Валидация каталогов: `valid=true`, 0 missing/extra/placeholder/plural/type ошибок; synthetic bad-catalog probe обнаружил missing, extra, placeholder mismatch, missing plural form — PASS.
- Разрешение ключей: 27/27 (100%); missing key логируется и fallback на English работает; unknown key возвращает sentinel.
- Плюрализация RU/UK/EN на 20 тестовых числах — PASS; форматирование чисел/дат/мм/площади — PASS (ru/uk: `1 234 567,89`, `26.12.2026`, `1 500,25 мм`, `45,50 м²`; en: `1,234,567.89`, `12/26/2026`, `1,500.25 mm`, `45.50 м²`).
- `Sketchup::Text` аннотации: 9 строк (RU/UK/EN), save `P-12_localization_annotations.skp` 335 481 байт, reopen и точное сравнение строк — PASS, порядок сохранён.
- HtmlDialog/CEF: DOM 42/42 PASS, `display_result.json` записан; UA Chrome `149.0.7827.156 SketchUp Pro/27.0 (PC)`.
- **Скриншот (23:22:13):** визуально подтверждены корректные RU/UK/EN глифы в колонках HtmlDialog (включая NBSP, `²`, `І`, `ї`, апостроф) и в 3D-аннотациях модели, без «кракозябр» и квадратов. Наблюдение: 3D-аннотации частично визуально накладываются друг на друга из-за малого шага размещения x=300 мм в прототипе; на читаемость глифов не влияет.

## 7. Measurements

- Ключей EN: 9 leaf; resolved 27/27 (3 locale).
- Глифы/DOM: 42/42 exact text items; 9 SKP annotations; SKP 335 481 байт.
- Runtime pure logic: 0 mismatches; plural categories/forms all true; formatting all_match=true.

## 8. Evidence

- `ElectroPro_Windows_2027_run3_evidence.zip` → `P-12_localization/20261226T212135Z_x64-mswin64_140/{result.json,display_result.json,P-12_localization_annotations.skp}` (9/9 PASS).
- Скриншот `Снимок экрана 2026-12-26 232213.png` (получен от пользователя): HtmlDialog RU/UK/EN, DOM 42/42 и 3D-аннотации.
- Лог `Windows_2027_run3.txt`: DOM report и обновление result.json.

## 9. Findings

- Локализация без внешних библиотек (stdlib `json`/`date`) работает в SketchUp Ruby 3.4.9 на Windows 2027; locale-коды `ru`/`uk`/`en`, fallback, pluralization и форматирование подтверждены.
- `Sketchup::Text` на верхнем уровне модели корректно сохраняет и восстанавливает RU/UK/EN строки; HtmlDialog/CEF корректно отображает все глифы (включая NBSP, `²`, кириллицу/украинский).
- Визуальная компоновка аннотаций в 3D требует учёта: текущий шаг 300 мм приводит к перекрытию длинных строк; production-размещение должно вычислять отступы/выноски, но это не дефект шрифтов/локализации.
- macOS и системная украинская/русская локаль ОС не проверялись (HtmlDialog `locale_probe` показал `en-US`, при этом тексты RU/UK/EN отображались корректно).

## 10. Status

**Verified (Windows 2027)** — 9/9 автоматических проверок PASS + визуальный скриншот RU/UK/EN глифов HtmlDialog и 3D-аннотаций; macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-20` и `ARCH-16` для Windows 2027 подтверждены: коды `ru`/`uk`/`en`, fallback, pluralization, форматирование и отображение без внешних зависимостей работают. В production-геометрии аннотаций требуется избегать перекрытия текста (layout/offset), но локализационные контракты `localization.md` не меняются.

## 12. Recommendation

1. Учесть в production-размещении текстовых аннотаций расчёт отступов/выносок, чтобы исключить перекрытие длинных RU/UK строк.
2. Повторить P-12 на macOS с проверкой системной локали и шрифтов.
3. Зафиксировать `locale_probe`/CEF UA в evidence (уже есть в display_result.json).
