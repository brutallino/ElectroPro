# P-06 — Units, Placement & Wall Surface Geometry

## 1. Metadata

| Поле | Значение |
|---|---|
| Prototype ID | P-06 |
| Area | mm ↔ SketchUp internal units, transforms, raycast surfaces/normals, nested face resolution, 1000 placements, mirrored/scaled transforms |
| Scripts | `prototype/P-06_geometry/run.rb` |
| Instructions | `prototype/P-06_geometry/README.md` |
| Prototype version | 1.0.0 |
| Report date (UTC) | 2026-12-26 |
| Report status | `Verified` |

## 2. Objective

Проверить точность преобразования мм ↔ внутренние единицы SketchUp, raycast по полу/стене/потолку и вложенной группе, нормали поверхностей, размещение 1 000 компонентов с ориентацией по нормали, а также наблюдаемое поведение зеркальных/масштабированных `Transformation`.

Связанные риски: **RISK-07**, **RISK-08** (частично **RISK-09** по геометрии).

Гипотеза: конвертация единиц и размещение компонентов по raycast точны и воспроизводимы с допуском ≤ 0,01 мм; особые transform-случаи можно явно обработать или ограничить.

## 3. Environment

Требуемая среда: SketchUp Pro 2024+ Windows/macOS отдельно; точные версии SketchUp/Ruby/ОС/CPU.

Фактическая среда: Linux x86_64 без SketchUp Pro; Ruby SketchUp недоступен. Локально выполнена только проверка синтаксиса `prototype/P-06_geometry/run.rb` через Ruby 3.0.2p107.

> **Историческая запись:** раздел 3 описывает среду подготовки до запусков; фактические результаты Windows 2027 — в разделах 6–10.

## 4. Test Cases

1. Round-trip 1 000 координат мм → internal → мм; максимальная ошибка должна быть ≤ 0,01 мм.
2. Создание пола/стены/потолка и raycast к каждой поверхности; проверка попадания, `Face` и нормали (dot > 0,99).
3. Raycast по вложенной группе; разрешение `instance_path` и нормали.
4. Размещение 1 000 компонентов: ошибка позиции каждого ≤ 0,01 мм.
5. Проверка ориентации локальной оси Z относительно нормали поверхности на всех 1 000 размещениях.
6. Проверка зеркального/масштабированного `Transformation` (наблюдаемое поведение, без скрытия результата).
7. Сохранение тестового SKP в evidence-каталог; фиксация времени размещения и размера файла.

## 5. Expected Results

- Максимальная ошибка преобразования координат и позиций размещения ≤ 0,01 мм;
- raycast находит все целевые поверхности, включая вложенную группу, с ожидаемой нормалью;
- 1 000 компонентов размещены с корректной ориентацией;
- зеркальные/масштабированные случаи задокументированы (обработаны или явно ограничены);
- время размещения и размер SKP зафиксированы.

## 6. Actual Results

**Windows 2027 (run4, `Windows_2027_run4`, 2026-12-26T21:38:14Z): 7/7 checks PASS; run2/run3 выявили дефекты прототипа, исправлены.**

- Units round-trip 1 000 координат: максимальная ошибка `1.455e-11 мм` (допуск 0.01 мм) — PASS.
- Raycast top-level floor/wall/ceiling: попадания в `(5000,5000,0)`, `(5000,0,2000)`, `(5000,5000,3000)` мм; нормали `[0,0,1]`, `[0,-1,0]`, `[0,0,-1]`; dot=1.0 — PASS.
- Raycast nested group: path `[Sketchup::Group, Sketchup::Face]`, hit `(5000,5000,2000)`, normal `[0,-1,0]`, dot=1.0 — PASS.
- 1000 placements: 1000 объектов, максимальная ошибка позиции `0.0 мм`, ориентация `min_normal_dot=1.0`, время `1.599 с` (1.599 мс/объект), ошибок placement нет.
- Mirrored/scaled `Transformation`: origin `(100,100,100)` мм, x-axis `[-1,0,0]`, determinant negative (`true`) — зафиксировано.
- Save `P-06_geometry_test.skp` 385 753 байт за 0.173 с — PASS.
- Дефекты run2/run3: `Geom::Vector3d#*` в SketchUp — cross product, не scalar multiply; исправлено на явное `Geom::Vector3d.new(normal.x * offset, ...)`; в run4 все placements PASS.

## 7. Measurements

- Max coordinate conversion error: `1.455e-11 мм` (3000 samples).
- Placements: 1000, max position error `0.0 мм`, min normal dot `1.0`, 1.599 с, 1.599 мс/placement.
- Raycast dot=1.0 для всех 4 поверхностей; nested path `[Sketchup::Group, Sketchup::Face]`.
- SKP: 385 753 байт; save 0.173 с.

## 8. Evidence

- `ElectroPro_Windows_2027_run4_evidence.zip` → `P-06_geometry/20261226T213814Z_x64-mswin64_140/{result.json,P-06_geometry_test.skp}` (7/7 PASS).
- Исторические run2/run3 архивы содержат failed checks по ошибке прототипа; после исправления run4 является итоговым.

## 9. Findings

- Единицы мм↔SketchUp внутренние дюймы и обратная конвертация точны на уровне `~1e-11 мм`; `Length#to_f` нужно использовать при операциях с `Vector3d` (в API `Vector3d#*` — cross product, скалярное умножение не оператор).
- `Model#raytest` корректно возвращает точку, путь и Face (включая вложенную группу) в SketchUp Pro 2027; нормали поверхностей и вложенной группы преобразуются корректно.
- Размещение 1000 компонентов по нормали с offset работает с нулевой ошибкой позиции и ориентацией dot=1.0; скорость ~1.6 с на 1000 объектов на данной машине.
- Зеркальный/масштабированный transform сохраняет отрицательный determinant и корректно наблюдается; правила ограничения reflection должны быть учтены архитектором для размещения.
- macOS не проверялась.

## 10. Status

**Verified (Windows 2027)** — 7/7 PASS; run4 подтверждает все критерии P-06. macOS не проверялась. Исторический статус до запусков: `Blocked`.

## 11. Architecture Impact

`RISK-07` и `RISK-08` для Windows 2027 подтверждены. Зафиксировать в geometry adapter: смещения через `Vector3d.new`/`length=` (не `*`), использовать raycast path/нормали и явную обработку mirrored determinant. `geometry_spec.md` не изменялся.

## 12. Recommendation

1. Использовать в production-коде явные helper-ы для скалярного умножения `Geom::Vector3d` и конвертации `Length#to_f`.
2. Повторить P-06 на macOS и сравнить время размещения/размер SKP.
3. Для mirrored/scaled instance согласовать с архитектором правило проверки ориентации (determinant < 0) до реализации размещения.
