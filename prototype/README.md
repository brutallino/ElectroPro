# ElectroPro SketchUp — Phase 0.8 Prototype Harness

Изолированная инфраструктура для практической проверки архитектурных предположений ElectroPro на реальном SketchUp Ruby API. Каталог `prototype/` **не является** production-кодом и не поставляется как часть плагина.

## Структура

```text
prototype/
├── README.md
├── shared/
│   ├── test_helpers.rb
│   ├── benchmark_helpers.rb
│   └── result_helpers.rb
├── P-01_environment/
├── P-02_storage/
├── P-03_operations/
├── P-04_identity/
├── P-05_persistence/
├── P-06_geometry/
├── P-07_geometry_rebuild/
├── P-08_bridge/
├── P-09_components/
├── P-10_performance/
├── P-11_export/
└── P-12_localization/
```

Отчёты находятся в `docs/validation/prototype_results/`, сводный отчёт — `docs/validation/phase_0_8_validation_report.md`.

## Требования к среде

- SketchUp Pro 2024 или новее;
- Windows и macOS проверяются отдельно;
- для каждого запуска фиксируются версии SketchUp, встроенного Ruby, CEF, ОС и архитектура CPU;
- рекомендуется запускать только на новой пустой модели или тестовой модели в отдельном временном каталоге;
- запрещено открывать рабочие/пользовательские `.skp` и записывать что-либо в каталог установки расширения;
- результаты пишутся в `docs/validation/prototype_results/evidence/<P-XX>/<UTC timestamp>_<platform>/` (переопределяется переменной `ELECTROPRO_PROTO_RESULTS_DIR`).

## Безопасность

- Скрипты с проверкой модели требуют пустую модель и отказываются работать с непустой (`assert_blank_model!`).
- Все тестовые файлы создаются в новых каталогах с уникальными именами; существующие файлы не перезаписываются.
- Прототипы не изменяют `ElectroPro.zip`, `docs/validation.zip`, исторические отчёты Phase 0.5 и утверждённую документацию.
- Переменные окружения:
  - `ELECTROPRO_PROTO_RESULTS_DIR` — альтернативный корень для evidence;
  - `ELECTROPRO_PROTO_KEEP_TMP=1` — сохранять временные каталоги;
  - `ELECTROPRO_CEF_VERSION` — строка версии CEF, если известна;
  - `ELECTROPRO_GIT_REVISION` — git revision для metadata;
  - `ELECTROPRO_PROTO_NO_AUTORUN=1` — загрузить скрипт без автоматического запуска.

## Как запускать скрипты в SketchUp

1. Запустите SketchUp Pro 2024+ с новой пустой моделью.
2. Откройте `Extensions → Developer → Ruby Console`.
3. Выполните:
   ```ruby
   load '/absolute/path/to/ElectroPro/prototype/P-02_storage/run.rb'
   ```
4. Для P-01 дополнительно следуйте `prototype/P-01_environment/README.md`.
5. Для P-08 диалог запускается скриптом; следуйте `prototype/P-08_bridge/README.md`.
6. Результаты и скриншоты приложите к соответствующему отчёту `docs/validation/prototype_results/P-XX_*.md`.

Скрипты используют только Ruby и API SketchUp; внешние gem-зависимости не требуются. Это не гарантирует работоспособность — проверка выполняется на целевых платформах.

## Порядок

1. P-01 — обязательна первой.
2. P-02, P-03, P-04, P-05.
3. P-06, P-07.
4. P-08.
5. P-09.
6. P-12.
7. P-10.
8. P-11 допускается параллельно после P-01.

## Граница ответственности

Прототипы не меняют ADR-015–ADR-018, Q-01–Q-25 и утверждённые спецификации. При расхождении ожиданий с фактическим поведением API фиксируется ограничение, доказательства и варианты решения для архитектора.
