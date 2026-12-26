# P-01 — Environment & Extension Loading

## Цель

Проверить минимальную среду Ruby Extension, регистрацию `SketchupExtension`, меню, toolbar, `UI::HtmlDialog` и двусторонний обмен Ruby ↔ JavaScript без production-классов ElectroPro.

## Состав

```text
P-01_environment/
├── environment_probe.rb
├── extension/
│   ├── electropro_prototype_p01.rb
│   └── electropro_prototype_p01/
│       ├── main.rb
│       ├── dialog.html
│       └── icon.png
└── README.md
```

## Подготовка окружения

1. Запустите SketchUp Pro 2024+ с **новой пустой моделью**. Не открывайте пользовательские/рабочие `.skp`.
2. Зафиксируйте версии SketchUp, Ruby, CEF, ОС и архитектуру CPU.
3. Скопируйте тестовое расширение в пользовательский каталог Plugins:
   - `extension/electropro_prototype_p01.rb` → `<Plugins>/electropro_prototype_p01.rb`;
   - каталог `extension/electropro_prototype_p01/` → `<Plugins>/electropro_prototype_p01/`.
4. Полностью перезапустите SketchUp. Расширение должно быть включено в Extension Manager как `ElectroPro Prototype P-01`.

## Сценарии проверки

1. **Загрузка:** после перезапуска нет ошибок загрузки; расширение присутствует в Extension Manager.
2. **Меню:** `Extensions → ElectroPro Prototype P-01 → Open P-01 test dialog` открывает диалог.
3. **Toolbar:** кнопка toolbar открывает/активирует тот же диалог.
4. **Ruby → JS / JS → Ruby:** нажмите `Run bridge self-test`; должен появиться статус `Self-test passed`.
5. **Повторный запуск:** нажмите `Run self-test 5 times`; счётчик dispatch должен расти ровно на 2 за один self-test.
6. **Закрытие/повторное открытие:** закройте диалог и откройте снова 3–5 раз; снова выполните self-test. Убедитесь, что нет дублирующихся ответов/обработчиков и в JSON-ответе `handler_registration_count` увеличивается на 1 на каждое новое окно.
7. **Повторный запуск SketchUp:** полностью закройте и снова запустите SketchUp; расширение должно загрузиться без ручных действий.
8. **Environment probe:** в Ruby Console выполните:
   ```ruby
   load '/absolute/path/prototype/P-01_environment/environment_probe.rb'
   ```
   Скрипт запишет `environment.json` и `result.json` в `docs/validation/prototype_results/evidence/P-01_environment/<timestamp>_<platform>/` (переопределяется через `ELECTROPRO_PROTO_RESULTS_DIR`).
9. **Windows/macOS:** повторите шаги 1–8 отдельно на Windows и macOS. Результат одной платформы не считается подтверждением другой.

## Критерии прохождения

- Расширение загружается без ошибок при старте и после перезапуска.
- Меню и toolbar работают.
- `HtmlDialog` открывается, закрывается и повторно открывается без дублирования обработчиков.
- Ruby ↔ JavaScript обмениваются Unicode-сообщениями без искажений.
- Environment probe фиксирует точные версии и доступность stdlib/API.

## Артефакты для отчёта

- `environment.json`, `result.json`;
- скриншоты диалога и содержимого Ruby Console при ошибках;
- строки версий SketchUp/Ruby/CEF/ОС и архитектуры CPU;
- отдельные результаты для Windows и macOS.

## Текущий статус

`Blocked`: в рабочей среде отсутствует SketchUp Pro 2024+ для Windows/macOS. Скрипты подготовлены, но не выполнялись.
