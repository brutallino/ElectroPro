# Owner Review — ADR-020 (PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION): Immutable Versioned ComponentDefinition and SketchUp Geometry Mapping

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Related: ADR-017 (Accepted), Q-03, Q-20, INV-09/INV-10, ADR-012; `data_model.md` §4; `geometry_spec.md`
- Baseline proposal: `docs/validation/phase_0_9/OPEN-08_component_definition_versioning.md`, `proposed_adrs/ADR-020_proposal.md`
- Owner decision record: [OWNER_DECISION_SESSION.md](OWNER_DECISION_SESSION.md) and [owner_decision_checklist.md](owner_decision_checklist.md) (2026-12-27)

## 1. Исходная проблема

P-09 Windows 2027 (`27.0.267`, Ruby 3.4.9) подтвердил (VERIFIED):
- 5 `ComponentDefinition` и 1000 `ComponentInstance` создаются; 1000 уникальных instance UUID; Definition не содержит project UUID.
- In-place изменение геометрии общего `Sketchup::ComponentDefinition` (3→4 entities) меняет геометрию **всех 200 ссылающихся экземпляров** (`all_shared_instances_see_mutated_definition_geometry=true`).
- `catalog_version_snapshot`/`catalog_name_snapshot` экземпляров не меняются автоматически (snapshot version 1); явная команда меняет snapshot только выбранного экземпляра.
- `make_unique` изолирует выбранный экземпляр, сохраняет UUID/snapshot/transform (delta 0.0), sibling остаётся на старом definition.
- `purge_unused` удаляет orphan definition без поломки ссылок (broken=0).
- Save As/reopen и 40 nested transforms — max error 0.0.

При этом ADR-017/Q-03/Q-20 требуют: ComponentDefinition — технический шаблон, CatalogItem — позиция поставщика, ComponentInstance — единственный владелец физического UUID; изменения каталога/определения не меняют существующие экземпляры автоматически; `Sketchup::ComponentDefinition` — только геометрия. Требуется разделить доменную версионность Definition и управление общей геометрией SketchUp, не смешивая идентичности.

**UNVERIFIED:** `ComponentInstance#definition=` существует в документации Ruby API (ruby.sketchup.com/Sketchup/ComponentInstance.html, accessed 2026-12-26), но не проверен с доменными Terminals/Connections; native nested edit; copy/paste ComponentInstance; macOS/2024; geometry restore after corruption.

## 2. Owner-approved architectural direction — D2 + G1 (2026-12-27)

### Level 1 — Domain Definition Versioning (D2)
- Опубликованная `ComponentDefinition` неизменяема. Каждая версия — отдельная доменная запись:
  - `entity_uuid` — идентификатор конкретной версии;
  - `definition_key` — стабильная семья/технический код;
  - `definition_version` — монотонный номер версии внутри `definition_key`;
  - неизменяемые поля шаблона: `name`, `category`, `dimensions_mm`, `terminal_templates`, `default_properties`, `geometry_asset`, `symbol_asset`, `properties`;
  - старые записи при миграции становятся версией 1 без переписывания UUID.
- `ComponentInstance.definition_uuid` указывает на **конкретную версию**; `catalog_snapshot.definition_version` согласован с ней.
- Изменение шаблона/каталога создаёт новую версию; существующие экземпляры остаются на старой версии до **явной** команды обновления выбранных экземпляров.
- CatalogItem указывает на конкретную версию `component_definition_uuid`; обновление CatalogItem не мутирует старые версии/экземпляры.
- Старые версии могут быть deprecated/tombstoned по явной политике; физический purge только когда нет активных ссылок и по правилам Q-12.

### Level 2 — SketchUp Geometry Sharing (G1)
- Один `Sketchup::ComponentDefinition` на одну доменную версию Definition.
- Явная связь mapping через атрибуты/маркеры: `domain_definition_uuid`, `domain_definition_key`, `domain_definition_version`, `geometry_asset_key`/hash; плюс `geometry_refs` индекс. Не полагаться на имя SketchUp definition.
- Новая доменная версия создаёт новый `Sketchup::ComponentDefinition` (с новыми маркерами); старые SketchUp definitions остаются для старых экземпляров, пока они существуют.
- `make_unique` — только для явной instance-specific geometry (пользовательские правки/вырезы); маркируется как instance-specific; доменное обновление не должно молча перезаписывать её.
- G4 (geometry hash dedup, переиспользование одного SketchUp definition для одинаковой геометрии разных доменных версий) — **опционально позже**, при доказанной выгоде и с явным refcount/mapping; не требуется для корректности v1.0.
- G2 (`make_unique` на каждый экземпляр) и G3 (уникальная геометрия на экземпляр) отклонены как default: для 1000+ экземпляров это кратно увеличивает размер SKP/память и замедляет save/open/purge; P-09/P-10 показывают эффективность shared geometry.

## 3. Связь ComponentInstance с версией Definition

- На экземпляре хранятся: `definition_uuid` (точная версия), `catalog_item_uuid` (nullable), `catalog_snapshot` (`definition_version`, `catalog_item_version`, `captured_at`, `critical_properties`), `functional_role`, `properties`, `geometry_ref`.
- `definition_key` не заменяет `definition_uuid` в ссылках экземпляра; связь «семья→версии» используется для выбора обновлений/UI, но не для автоматического определения версии экземпляра.
- После создания экземпляра его электрические/calibration-характеристики определяются snapshot + Terminal records, а не живым `ComponentDefinition`; изменение каталога не меняет их автоматически.

## 4. Обновление существующего Instance на новую версию

Обязательный сценарий (проектный, не реализован): команда `components.upgrade_definition` (или аналог) для выбранных экземпляров:
1. Валидация прав/ownership (Catalog + Component + Electrical/Connection при Terminal changes), проверка активных Terminals/Connections, DRC precheck.
2. Проверка совместимости старой и новой версии (см. §6). Несовместимые — не обновляются; пользователю показывается structured error/finding.
3. Построение плана миграции: old definition_uuid→new definition_uuid; old Terminal→new Terminal mapping где применимо; connections, которые остаются валидными; конфликтные connections; geometry mapping (new SketchUp definition); instance-specific geometry policy.
4. Одна SketchUp Operation: обновить `ComponentInstance.definition_uuid`, snapshot (явно, по подтверждённой команде), при необходимости обновить/создать/удалить Terminals только по правилам §5, обновить geometry projection (переназначить definition / создать instance-specific копию), выполнить connection migration/отметить конфликты, записать audit/revision.
5. Commit; abort при любой ошибке (никаких частичных обновлений/потерянных connections); revision/updated_at через ADR-019 journal; undo/redo с согласованными attrs/geometry/terminals (требует эксперимента).
6. UI обязан показать пользователю сравнение характеристик/терминалов и запросить явное подтверждение; catalog import сам по себе не запускает upgrade.

**Запрещено:** автоматически обновлять экземпляры при появлении новой версии каталога, при открытии файла, при импорте каталога, при copy/paste или при `purge_unused`.

## 5. Обновление Terminal

Terminal принадлежит ComponentInstance (Component module), `(instance_uuid, code)` уникально; Terminals создаются по `terminal_templates`. При upgrade версии Definition:

| Изменение шаблона Terminals | Правило |
|---|---|
| Тот же `template_id`/`code`/`function`, параметры не изменились или совместимо расширены | Terminal сохраняет свой `entity_uuid`, `instance_uuid`, position/direction snapshot обновляется/подтверждается; ElectricalConnection/ControlConnection остаются валидными |
| Добавлены новые Terminal templates | Новые Terminal records создаются с новыми UUID; существующие Terminals/connections сохраняются; DRC отмечает новые незанятые терминалы |
| Удалён/переименован code или изменён function/тип, к которому подключены существующие ElectricalConnection/ControlConnection | **Incompatible:** upgrade запрещён для затронутых экземпляров без явной миграции; автоматически удалять/пересоздавать Terminal/связи запрещено; structured error/DRC finding; пользователь должен явно отключить/мигрировать связи в отдельной команде |
| Удалён неиспользуемый Terminal (нет активных connections) | Допустимо только явной политикой миграции (tombstone Terminal? или удаление внутри команды с audit); рекомендуется tombstone/`deleted` semantics согласно Q-12; connections отсутствуют |
| Изменено количество полюсов/типов Terminal с несовместимой топологией | Blocked/incompatible; требуется явный migration plan/новая команда, не silent upgrade |
| Удалён/изменён Terminal, но connections были созданы к другому Terminal того же code? | Не сопоставлять эвристически; compare by template_id/code/function and explicit mapping only; ambiguous → conflict/user decision |

Правила:
- **ElectricalConnection/ControlConnection не удаляются, не дублируются и не перенаправляются молча.** Если Terminal удалён/несовместим, upgrade останавливается до решения пользователя; существующие связи и исходный экземпляр остаются нетронутыми (atomic abort).
- Явная migration команда для Terminals/Connections должна создавать/подтверждать mapping old Terminal UUID→new Terminal UUID; `from/to` connections обновляются только явно, с проверкой INV-12/13/14; ControlConnection не создаёт ElectricalConnection.
- `ProtectionDevice` specialization ключуется `instance_uuid`; при upgrade базового экземпляра его электрические поля/snapshot не должны автоматически меняться; изменение электрических характеристик требует отдельной ElectricalService команды/DRC.

## 6. Совместимость старых и новых версий

Предлагаемая классификация (рекомендация, требует утверждения формата):
- **Compatible:** same terminal template IDs/codes/functions (или только добавлены новые), anonymous properties compatible, geometry version change only; snapshot critical properties могут измениться, но пользователь подтверждает upgrade.
- **Partially compatible:** added terminals (safe, new unconnected), non-critical visual/geometry changes, catalog metadata changes; upgrade allowed with explicit user confirmation; ElectricalConnections preserved.
- **Incompatible:** removed/retyped/renamed terminal templates with active connections; changed terminal function/code used in connections; changed electrical types/ratings incompatible with existing circuit/snapshot; broken geometry asset; geometry/definition mapping absent. Upgrade blocked for affected instances unless explicit migration/resolve; old version remains valid.
- Версия шаблона: `definition_version` integer + compare template signature/hash; опционально semantic compatibility metadata (`compatible_from_versions`, `compatibility`) в properties/каталог; не полагаться только на номер версии.
- Старые проекты остаются на старых определениях и snapshot; новый каталог не ломает их; миграция старого проекта при необходимости явная, с backup/revision.
- Где хранить правила совместимости (в properties/каталоге/коде) — owner/architecture decision; не менять `ComponentDefinition` immutable fields после публикации.

## 7. Instance-specific geometry и правила `make_unique`

- `make_unique` применяется только при явной команде пользователя/системы для instance-specific geometry override (например, пользователь отредактировал геометрию экземпляра или нужен уникальный вариант). Не использовать как default для catalog upgrade.
- После `make_unique` экземпляр получает отдельный `Sketchup::ComponentDefinition` с маркером `instance_specific=true` и базовой ссылкой на доменную версию/`base_definition_uuid`; доменный `definition_uuid` (техническая версия) и snapshot не меняются без явного решения; `geometry_ref` указывает на instance-specific geometry + `geometry_version`.
- Upgrade definition для экземпляра с instance-specific geometry: по умолчанию сохранять custom geometry или требовать явного выбора пользователя «оставить custom / заменить на новую версию / создать новый вариант»; никогда не перезаписывать молча.
- Copy/paste instance-specific geometry: копия получает новый domain instance UUID; geometry definition может быть shared/cloned SketchUp; marker `instance_specific` и mapping должны сохраняться/реконцилироваться (ADR-021).
- `purge_unused` не должен удалять instance-specific/используемые definitions; чистить только явно разрешённые и неиспользуемые.
- Undo/Redo `make_unique`/upgrade: одна операция/один commit; проверить, не остаются ли orphan definitions после Undo (cleanup policy).

## 8. Восстановление геометрии после изменения/повреждения SketchUp ComponentDefinition

- Обнаружение: `geometry_refs` валидирует `domain_definition_uuid/key/version`, `geometry_asset_key`/hash, geometry_version, root marker; при открытии/команде reconcile.
- Сценарии:
  1. **SketchUp definition отсутствует/повреждена/не совпадает marker** → finding; восстановление проекции из доменного `geometry_asset`/новой версии definition через GeometryService внутри явной команды rebuild; UUID экземпляра/терминалов/связей сохраняются; новый revision.
  2. **SketchUp definition изменена нативно** → для shared definition это влияет на все экземпляры версии; обнаружить mismatch/hash и потребовать явного решения: зафиксировать новую версию/форк или перестроить из доменной версии; не перезаписывать автоматически пользовательскую геометрию молча.
  3. **Instance-specific geometry повреждена** → восстановить/сохранить как finding; не заменять на shared без согласия пользователя.
  4. **Неизвестный/отсутствующий geometry_asset** → quarantine/finding; нельзя угадывать геометрию; old domain/Terminal/connections сохраняются.
  5. **Частичное восстановление** → abort операции, старое состояние сохраняется; отчёт structured error; повтор только явной командой.
- Восстановление никогда не изменяет электрические характеристики/`catalog_snapshot` существующих экземпляров; только geometry projection.

## 9. Обязательные инварианты

- ComponentDefinition immutable после публикации; изменение = новая версия с новым `entity_uuid`/версией; существующие экземпляры/связи не меняются автоматически.
- ComponentInstance всегда ссылается на существующую активную версию Definition; `catalog_snapshot` согласован; обновление только явной командой.
- Terminals принадлежат instance; `(instance_uuid, code)` уникально; ElectricalConnection/ControlConnection валидны (2 различных существующих терминала) после любого upgrade; никакого автоматического создания/дублирования/удаления связей.
- `Sketchup::ComponentDefinition` mapping явный по markers; имя не идентичность; instance-specific geometry не перезаписывается молча.
- Undo/Redo/abort сохраняют согласованность definition/terminal/connection/geometry/revision; purge не ломает используемые ссылки; старые версии не удаляются, пока используются.

## 10. Альтернативы

- D1 mutable + snapshots: недостаточно для geometry isolation; риск неявных изменений электрических/геометрических характеристик.
- D3 family+version table: нормализованнее, но добавляет новый тип/миграции; не требуется для v1.0.
- G2 make_unique per instance/G3 unique geometry: неприемлемый рост SKP/памяти на 1000+ экземпляров.
- G4 hash dedup: опционально позже; не решает domain versioning.
- Отказ от версионирования и запрет изменения каталога после публикации: слишком ограничивает каталог; не рекомендуется.

## 11. Последствия и риски

- Плюсы: визуальная/электрическая изоляция обновлений, audit/version history, явная миграция, сохранение shared geometry эффективности, совместимость старых проектов.
- Минусы: рост числа definitions/версий и SKP размера при многих версиях; нужен retention/purge; усложнение Catalog/Component/Geometry/Electrical/Connection; миграция существующих проектов; необходимость UI выбора версии/совместимости.
- Риски: несовместимые Terminal/Connection миграции; `ComponentInstance#definition=` с существующими Terminals не проверен; native edits shared definitions; orphan cleanup после Undo; копирование definitions/attributes; производительность 1000+ versions и DRC; `geometry_asset` доступность/версионирование; пользовательские ожидания.
- Ограничения API: SketchUp shared definition by design; in-place edit влияет на всех; `make_unique` создаёт копию geometry; `definition=` поведение с observers/Undo требует теста; `purge_unused` только definitions list API; native user edits не перехватываются полностью (P-07 remaining).

## 12. Совместимость с Q-01…Q-25 и ADR-015…ADR-018

- **Q-03/Q-20/ADR-017:** сохраняет разделение Definition/CatalogItem/Instance, Device/ProtectionDevice specialization; не позволяет каталогу автоматически менять экземпляры и электрические характеристики; `Sketchup::ComponentDefinition` остаётся geometry representation.
- **Q-18:** Catalog владеет ComponentDefinition/CatalogItem, Component — Instance/Terminal/geometry lifecycle, Electrical — электрические поля, Connection — связи; upgrade — координированная команда через Application Services владельцев, без прямого межмодульного изменения.
- **Q-08/Q-09/ADR-016:** Terminals/connections сохраняются раздельно; upgrade не создаёт/не дублирует/не смешивает Electrical/Control connection; ProtectionDevice/panel links не меняются автоматически.
- **Q-10/Q-11/Q-12/Q-24/Q-25:** UUID/geometry refs/revision/tombstones/reconciliation; новые версии/upgrade — operations с revision; старые версии tombstone/purge явно.
- **ADR-015/ADR-018:** не затрагиваются (Cable/Routing/Spatial semantics unchanged).
- **ADR-012 (Proposed):** согласуется с catalog snapshots; ADR-020 уточняет implementation, не меняя Approved ADR.

## 13. Непроверенные гипотезы

- `ComponentInstance#definition=` при существующих Terminals/Connections/snapshot и geometry_refs; сохранение/изменение persistent_id, Undo/Redo, observers.
- `make_unique` в одной Operation с domain records/terminals/connections; копирование instance-specific geometry.
- Native редактирование shared definition и nested geometry; обнаружение/восстановление после повреждения; copy/paste definitions между моделями.
- Поведение `purge_unused` после Undo/Redo и с instance-specific definitions; размер SKP/производительность при множестве версий.
- macOS/SketchUp 2024; поведение observers/undo при массовом upgrade 1000 экземпляров.
- Точные правила совместимости версий/терминалов требуют доменного решения (не только API).

## 14. Owner decision recorded — 2026-12-27 / remaining implementation-validation questions

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — Owner decision: APPROVED — D2 + G1.**

Mandatory architectural direction:
1. Domain `ComponentDefinition` is immutable and versioned.
2. Each Domain `ComponentDefinition` version has a separate corresponding SketchUp `ComponentDefinition`.
3. `ComponentInstance` references a specific Definition version.
4. Updating a CatalogItem or ComponentDefinition must not automatically modify existing instances.
5. Upgrading an existing ComponentInstance to another Definition version requires an explicit user operation.
6. `make_unique` must be used when instance-specific geometry modification requires it.
7. Preserve ADR-017 identity semantics: UUID belongs to `ComponentInstance`; shared `ComponentDefinition` does not receive an instance UUID.
8. Preserve the distinction between domain Definition and SketchUp geometry representation.

No automatic migration or implicit upgrades of existing instances.

Formal ADR lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**. ADR-017/ADR-018/Q semantics remain unchanged.

**Remaining implementation and validation gates:** Definition version persistence and retrieval; instance-to-version reference integrity; explicit upgrade workflow; geometry/domain consistency; Undo/Redo behavior; Save/Save As/reopen behavior; migration and backward compatibility; performance and memory impact; `ComponentInstance#definition=` with Terminals/Connections, `make_unique`, native nested edits, copy/paste, Undo/Redo/purge, 1000-instance upgrade performance, Windows/macOS compatibility. Existing UNVERIFIED hypotheses above remain UNVERIFIED; no implementation or validation guarantee is claimed. Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) remains the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED. Phase 1 has NOT started.
