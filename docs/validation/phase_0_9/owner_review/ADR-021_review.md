# Owner Review — ADR-021 (PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION): UUID Reconciliation and Domain Copy Semantics

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (formal ADR lifecycle: **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation gates remain; not Implemented/Verified/Production-ready/Fully validated; Phase 0.9 remains **COMPLETED WITH BLOCKERS**; Phase 1 has NOT started)
- Related: ADR-004/ADR-008/ADR-016/ADR-017, Q-10/Q-11/Q-12/Q-24, INV-01/02/03/11–14/24/30/31; `geometry_spec.md` §2/§4; `data_model.md` §4/§5
- Baseline proposal: `docs/validation/phase_0_9/OPEN-09_uuid_reconciliation.md`, `proposed_adrs/ADR-021_proposal.md`
- Owner decision record: [OWNER_DECISION_SESSION.md](OWNER_DECISION_SESSION.md) and [owner_decision_checklist.md](owner_decision_checklist.md) (2026-12-27)

## 1. Исходная проблема и противоречие P-04/P-09

- **VERIFIED Windows 2027 P-04 run4:** native copy/paste группы `P04_Root` в той же модели дал `entity_count=2000`, `duplicate_count=1000`: все 1000 `entity_uuid` дочерних ComponentInstances (включая nested) продублированы; сканер обнаружил 1000 duplicate groups. Атрибуты копируются вместе с геометрией группы.
- **P-09 run2:** manual scan `P-09_catalog_components.skp`: `instance_count=1000`, `duplicate_group_count=0`; в отсканированной модели не было лишнего экземпляра. Автоматический clone-тест симулировал копирование атрибутов через Ruby `set_attribute`, не native UI. Причина (не выполнена вставка/активная вкладка MDI/особенность копирования ComponentInstance) не установлена; native copy/paste ComponentInstance остаётся **UNVERIFIED**.
- Нельзя делать вывод о поведении API по одному тесту; требуется controlled test (ниже). Но независимо от результата нужна **доменная семантика Copy/Paste**, а не только устранение дублей UUID.

## 2. Owner-approved mandatory fail-closed reconciliation direction — доменная семантика Copy/Paste (2026-12-27)

Главный принцип: **копирование физического объекта не означает автоматическое копирование его внешних электрических/управляющих связей.** Copy/Paste — явная доменная операция с определёнными границами копируемого набора, сохранением оригинала и новыми UUID для копий. Обнаружение дублей UUID — read-only; изменения только по явной команде/решению пользователя в одной SketchUp Operation.

### 2.1 Три обязательных сценария

#### Сценарий 1 — Копирование одного устройства
- Создаётся новый `ComponentInstance` с новым `entity_uuid` (UUID v4), новый domain record, `definition_uuid`/`catalog_snapshot` копируются из оригинала (без автоматического upgrade definition); original UUID/attributes/geometry не меняются (кроме новых persistent_id/path у копии).
- Для копии создаются новые `Terminal` records с новыми `entity_uuid` (по шаблонам `terminal_templates` версии definition), `instance_uuid=new instance UUID`, те же `template_id`/`code`/`function`/position snapshot; original Terminals не меняются.
- **Внешние ElectricalConnection и ControlConnection автоматически не копируются.** Копия устройства по умолчанию не подключена; `electrical_connections`/`control_connections` оригинала не изменяются; никакие новые связи не создаются.
- Если оригинал — `ProtectionDevice` specialization (тот же UUID, что ComponentInstance), запись специализации для копии использует новый `instance_uuid`; `panel_uuid`/`CircuitProtectionLink` не копируются автоматически (ElectricalService explicit assignment).
- Catalog snapshot: копируется snapshot оригинала (фиксированные electrical properties), не текущее содержимое каталога; UI/DRC информирует; явный upgrade — отдельная команда по ADR-020.
- Результат: две независимые физические сущности; original connections остаются привязанными только к оригиналу; copy unconnected; DRC/UI показывает отсутствие связей у копии.

#### Сценарий 2 — Копирование группы устройств
- **Границы копируемой группы (copy set):** явно выбранный пользователем корень(и) (SketchUp Group/ComponentInstance/набор entities) + все вложенные Group/ComponentInstance, принадлежащие этому поддереву и имеющие ElectroPro markers/UUID; Group без domain UUID — геометрические контейнеры; Marker `electropro_root` внутри копируемого поддерева — конфликт (см. §5).
- Все скопированные `ComponentInstance` получают новые `entity_uuid`; все их `Terminal` — новые UUID. Вложенные Group/ComponentInstances обрабатываются рекурсивно; hierarchy/transforms сохраняются; новые `geometry_refs` с новыми persistent_id/instance_path; mapping old UUID→new UUID строится для всего copy set.
- **Внутренние связи** между устройствами copy set должны сохраняться, **если их семантика допускает копирование**: связь считается внутренней, если обе её конечные Terminal принадлежат скопированным ComponentInstance внутри copy set и обе Terminal имеют mapping old→new. Такая связь пересоздаётся/переписывается на новые Terminal UUID с новым `entity_uuid` (новый ElectricalConnection/ControlConnection object) и сохраняет `from/to`, `control_role`, circuit/`controlled_circuit_uuid` при валидности; не ссылается на старые Terminal UUID.
- **Внешние связи** (хотя бы один endpoint вне copy set) автоматически не переносятся. Связи оригинала остаются с оригинальными устройствами; для копий внешние связи не создаются; в отчёте/DRC фиксируются `external_connections_not_copied` с перечнем. Если внешний endpoint тоже копируется в этом же copy set (входит в группу), связь классифицируется как внутренняя; если вне — внешняя.
- Если группа включает связанные устройства, семантика circuit/panel: копии не наследуют Circuit/ElectricalPanel/ProtectionDevice links автоматически; ElectricalConnection.circuit_uuid для внутренних копий допускается только после проверки, что circuit принадлежит/скопирован? Рекомендация по умолчанию: внутренние ElectricalConnection сохраняют `from/to` и `cable_core_uuid` при валидности, а `circuit_uuid` **не копируется автоматически**, если только ElectricalService не подтвердит; иначе link на существующую Circuit мог бы незаметно расширить цепь. Точная политика остаётся implementation/validation gate; консервативный default: `circuit_uuid=null` для скопированных connections, DRC отмечает; original connections не меняются.
- Результат: копия группы — новые физические устройства с восстановленной внутренней топологией и без внешних связей; original группа и её внешние/внутренние связи не изменены.

#### Сценарий 3 — Копирование группы с внутренними и внешними связями
- Внутренние связи восстанавливаются по mapping (как в сценарии 2), новые UUID connection/terminals.
- Внешние связи **требуют отдельной политики**: default — не переносятся; original external connections остаются на оригиналах; копия имеет finding/список внешних связей. Явная команда `copy_with_external_connections` допускается только если пользователь явно выбрал целевые объекты/новые endpoints (или целевые объекты также включены в copy set) и подтвердил mapping; иначе внешняя связь не создаётся.
- Неоднозначные случаи (endpoint вне группы, несколько кандидатов, отсутствующий terminal/definition, часть subtree скопирована, конфликт circuit/panel) переводятся в **quarantine/finding** или требуют явного решения пользователя; автоматическое угадывание/создание связей запрещено. Quarantine не удаляет domain/geometry; помечает finding и блокирует destructive actions до решения.
- Никакое автоматическое создание ElectricalConnection из ControlConnection или наоборот; ADR-016/Q-09 сохраняется.

### 2.2 Определение границ копируемой группы (предлагаемые правила)

- **Явный выбор (copy set):** пользователь выбирает один или несколько корневых объектов в модели/UI; UI/сервис определяет set как выбранные объекты + всех потомков (Groups/ComponentInstances) + связанные Entities с ElectroPro UUID, находящиеся внутри выбранных Group/ComponentInstance definitions? (уточнить: ComponentInstance definition geometry — shared, не копировать definition geometry как domain entities; сам instance входит в set).
- **Group как контейнер:** top-level Group (например, `P04_Root`) и вложенные Group считаются контейнерами; ComponentInstance внутри них — domain entities; Group with `electropro_root` markers — project root container, не domain instance.
- **Принадлежность connection:** internal iff both endpoint Terminals resolve to ComponentInstances in copy set AND both terminals are copied (mapped), and connection is included by semantics (same source copy subtree/selection). If source connection has endpoints in two different selected groups both included, internal; if one outside, external. If Terminal missing/ambiguous, finding.
- **External objects:** model objects outside selection/copy set; also project entities outside geometry selection referenced by connection/circuit, other models, unconverted JSON records.
- **Partial selection:** копирование только части вложенных/атрибутированных entities → partial copy finding; no auto completion; пользователь решает.

### 2.3 Вложенные Group и ComponentInstance

- Recurse по subtree: preserve group hierarchy/names/transforms; Groups may be copied as SketchUp groups with their attributes; if Group has ElectroPro domain UUID? Groups are generally geometry containers, not domain entities (unless explicitly marked by module), copy container geometry without inventing domain UUID; nested ComponentInstances each new domain UUID.
- Shared `Sketchup::ComponentDefinition`: copy may share/clone SketchUp definition; preserve definition version reference (ADR-020) and markers; if copy creates new SketchUp definition, reconcile via markers; `instance_specific` geometry (make_unique) semantics preserved; never infer domain identity from SketchUp definition name.
- Nested ComponentInstance inside ComponentDefinition? ComponentInstance#definition geometry may contain nested instances; copying an instance shares definition geometry; nested instances in shared definition are not per-instance domain entities unless explicitly represented; geometry/domain reconciliation must not create duplicate domain instances from shared definition contents. Only SketchUp entities actually placed in model tree (groups/instances in model paths) are candidates for copy; definition-internal instances are part of shared geometry and not independently copied per instance. Need explicit test.
- `instance_path` of copies updated; `geometry_refs` validated; nested original paths untouched.

### 2.4 Сопоставление старых и новых UUID

- `mapping` (`copy_set_id`, source entity/terminal UUID → new UUID) строится до мутации в `ReconciliationPlan`; deterministic ordering; new UUID v4; old→new map persists in operation report/service journal (idempotency), not as domain reference to old UUID unless audit metadata in properties? Recommended audit fields: `copied_from_entity_uuid` optional non-identity provenance; implementation/audit detail remains validation gate; do not use old UUID in identity/references; could store in service/reconciliation report only. Avoid two active entities with same UUID; copy gets new `entity_uuid`; mapping used only to rewrite internal connections/terminals within same transaction.
- Terminals mapping: old Terminal `(source_instance_uuid, code)` → new Terminal `(new_instance_uuid, code)`; only same code/template/function compatible; if missing template/ambiguous → finding/quarantine.
- Connections mapping: internal ElectricalConnection old→new connection UUID; `from_terminal_uuid`/`to_terminal_uuid` replaced via terminal map; `cable_core_uuid` remains valid only if referenced cable/run also in copy set/unchanged valid; otherwise null/finding; `circuit_uuid` policy explicit (conservative null unless owner approves copy with circuit mapping).
- ControlConnection mapping analog: new UUID, endpoints mapped, `control_role` copied, `controlled_circuit_uuid` mapped only if valid/copied/approved else null/finding; no auto ElectricalConnection.
- ProtectionDevice/other specializations: new instance UUID key; no auto panel/circuit/protection links.

### 2.5 Восстановление связей Terminal

- New Terminals created from definition version `terminal_templates` snapshot; if source Terminal snapshot exists and template compatible, preserve `code/template_id/function/position` (or definition update policy if definition changed? copy uses source definition version/snapshot; no automatic upgrade).
- `(instance_uuid, code)` unique; no reuse old UUID; source terminals/connections unchanged; DRC verifies; copied internal connections link new terminal UUIDs; external links absent.
- If source has missing/invalid terminal references or template not found: copy can proceed without that terminal/connection? Recommend copy instance with finding/quarantine of affected connection; never silently create/guess; user decision.

### 2.6 Поведение при Undo/Redo

- Reconciliation/copy command is one SketchUp Operation; abort on any error; no partial new UUID/domain records/geometry.
- Undo restores pre-copy duplicate/geometry attrs/removes new records; journal records new revision (ADR-019); after Undo, copies disappear/old attrs restored; do not silently auto-repeat reconciliation on next scan; finding persists or re-detected; user re-confirms.
- Redo restores committed reconciliation state (if SketchUp Redo available; journal records new revision). Mapping/idempotency record in service journal remains; mark result_undone maybe; replay same request_id after Undo returns stored response without re-executing (Q-17) — UI must not assume model currently contains copied objects; exact `result_undone` contract remains deferred implementation/validation gate.
- If Undo partially unsupported for some model records, test `Sketchup.undo` with attrs/terminals/connections; abort/rollback guarantees.

### 2.7 Идемпотентность reconciliation

- `request_id`/`reconciliation_id` unique; idempotency journal keyed `(project_uuid, request_id)` in service journal (ADR-019); repeat completed returns stored response; pending/running returns `API_REQUEST_IN_PROGRESS`; unknown/expired → explicit conflict, not re-execute blindly.
- Detection scan read-only and repeatable; does not allocate UUIDs; plan deterministic given model snapshot and copy_set; optimistic concurrency check `revision`/content hash before execute; if model changed between plan/execute → abort/rescan.
- On partial/copy failure abort transaction; no UUID/record left; retry same request_id after failure? If failed recorded, retry may execute new operation? Q-17 says completed/failed stored response replay; exact retry-after-failure policy remains deferred contract/validation gate (ADR-019 D019-08); recommend explicit retry policy/new request id if approved; P-08 only tested completed replay/timeout, not failed command retry. Important gate.
- `copy_set_id` deterministic/derived from operation_id + selection signature; mapping recorded in reconciliation report outside Operation after commit; if record write fails, recovery via model markers/journal.

### 2.8 Частично скопированные объекты

- Partial copy (не все nested instances/terminals скопированы, отсутствует definition/geometry, скопирован Group без domain UUID, потеряны attributes): read-only detection reports partial/missing/orphan; no auto completion/creation; quarantine/finding; user chooses accept/reject/manual create; domain data not deleted.
- Copied ComponentInstance without ElectroPro attributes (native paste didn't copy attrs or user copied geometry) → orphan geometry; do not assign arbitrary UUID automatically without explicit "adopt as new component" command; if adopted, require definition/version/terminals setup; otherwise quarantine/report.
- Partially copied connections: if source copy set includes only one endpoint, connection considered external/partial; not copied; finding; no silent link to original terminal.
- Partial operation aborted by error → no partial state; recovery via retry/new explicit command.

### 2.9 Невозможность достоверно определить оригинал

- Original only if exactly one occurrence matches active domain record + geometry_ref/type/role + project_uuid; if two or none match, or duplicate group with identical attributes/persistent history lost, mark `UUID_RECONCILIATION_AMBIGUOUS`; no mutation; quarantine/report; user chooses keep original/copy new UUID/cancel; cannot auto-delete; cannot guess by persistent_id/order/name.
- If source geometry detached/unknown project markers, stop auto reconciliation; project identity conflict via ADR-022.

## 3. Алгоритм (сводно)

1. **Read-only detection (trigger: open, deferred after paste/duplicate transaction, explicit validate/reconcile, before export validation):** verify project/root context; load domain records/geometry_refs/tombstones; traverse model tree; classify occurrences valid/duplicate/missing/orphan/conflict/ambiguous; build `ReconciliationPlan` (no mutation).
2. **User decision/UI:** show groups, internal vs external connections, terminals, definition versions, partial/ambiguous; defaults preserve original, no external connections; user confirms; plan validates against current revision.
3. **Execute explicit command (one Operation):** idempotency check; apply new UUIDs/domain records/terminals; rewrite only internal connections per mapping (with conservative circuit policy); create geometry_refs; mark audit/report; commit or abort; no file writes inside Operation.
4. **Post-commit:** ADR-019 revision/updated_at/journal; manifest/content_hash/rev; DRC invalidated/recalc; reconciliation report/event; save/reopen maintains findings/new UUIDs; effects on Undo/Redo per §2.6.
5. **Recovery:** failed plan/operation abort; journal/checkpoint per ADR-019; ambiguous/partial findings never silently resolved; retry uses idempotency policy.

## 4. Обязательные инварианты

- Original UUID/terminals/connections untouched; every copied domain entity/terminal/connection gets new UUID; no duplicate active UUID (INV-01/02); no auto deletion of domain/geometry.
- Copied device/group default has no external connections; internal group connections only when both endpoints copied and semantics compatible; no auto ElectricalConnection/ControlConnection cross-creation; circuit/panel/protection links not auto assigned without explicit approval.
- Terminals new UUID, belong to new instance; `(instance_uuid, code)` unique; connections connect two distinct existing terminals; ADR-016 separation preserved.
- Copy/reconciliation one Operation; abort atomic; Undo/Redo/journal/revision consistent; idempotent request; geometry refs updated; no silent QUARANTINE deletion.
- Detection read-only/deferred; no mutation inside observer callback; no external file writes inside Operation (Q-15).

## 5. Альтернативы

- Auto-rewrite duplicates immediately: rejected (destructive/ambiguous/electrical link risk).
- Auto-copy all connections/circuits: rejected (duplicate/illegal connections, circuit/panel invariant violations).
- Ignore duplicates/flatten geometry only: rejected (INV-02/Q-24, hidden duplicate electrical topology).
- Always quarantine copies until manual domain creation: safer but high UX friction; could be fallback mode for partial/ambiguous; recommended default explicit accept per copy/group.

## 6. Последствия и риски

- Плюсы: определённая доменная семантика copy/paste, защита electrical topology, сохраняются internal connections групп, audit/reversibility, совместимость ADR-016/017/Q-24.
- Минусы/сложность: copy set boundary/UI, mapping old/new, Terminals/Connections migration, group semantics, partial/ambiguous quarantine, Undo/Redo/idempotency interplay, DRC/UI warnings; требуется значительный набор тестов.
- Риски: native ComponentInstance copy attrs неизвестен; выбор границ группы может быть неоднозначен; circuit/controlled_circuit policy требует owner решения; internal copy ElectricalConnection.circuit_uuid политика; idempotency после Undo/retry failed; performance 1000 копий; nested component definitions/shared geometry; copy между моделями/project_uuid; macOS/2024.
- Ограничения API: native copy/paste behaviour SketchUp не контролируется полностью; observers только событие после факта; атрибуты на Group/Instance могут копироваться не так, как ожидается; shared definitions не различают инстансы внутри definition; Undo stack semantics (new op clears Redo); нет API для атомарной связи model+journal.

## 7. Совместимость с Q-01…Q-25 и ADR-015…ADR-018

- **ADR-016/Q-07/Q-09:** Terminal/ElectricalConnection/ControlConnection раздельны; никакого auto cross-create; membership via Terminal+ElectricalConnection; copy semantics не вводит circuit_uuid на ComponentInstance.
- **ADR-017/Q-03/Q-20:** ComponentInstance sole owner UUID; Definition/Catalog snapshot preserved; copied instances reference same definition version unless explicit upgrade (ADR-020); no auto catalog change.
- **Q-08:** ProtectionDevice same instance UUID; panel/circuit links explicit; no auto duplication.
- **Q-10/Q-11/Q-12/Q-24/Q-25:** UUID identity, tombstones, revision/updated_at via ADR-019, reconciliation no silent deletion/duplication; geometry root/markers.
- **ADR-015/ADR-018:** no Cable/Routing/Spatial entity semantics changes.
- **Q-15/Q-17:** one Operation; file writes post-Operation; idempotency queue/replay; timeout rules.

## 8. Непроверенные гипотезы

- Native copy/paste of a single `ComponentInstance` (attributes/definition/Terminals?) on Windows 2027/macOS in same active model with pre/post count; ctrl+C/V behavior with shared definitions.
- Copy between models; copy whole `ElectroPro_Root`/nested groups; copied definition marker attributes; `make_unique` instance geometry copy.
- Undo/Redo of full reconciliation with new records/terminals/connections inside one Operation; atomic abort behavior.
- Copy/reconciliation performance for 1000 duplicates; DRC integration; idempotency journal/sidecar crash/timeout as ADR-019.
- Whether internal group connections copy policy by default expected by users/owner; circuit/controlled_circuit mapping policy.

## 9. Owner decision recorded — 2026-12-27 / remaining implementation-validation questions

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 — Owner decision: APPROVED with mandatory fail-closed reconciliation.**

Mandatory architectural direction:
1. Original objects retain their UUIDs.
2. Confirmed copies receive new UUIDs.
3. Copied instances receive new UUIDs for their Terminals.
4. External `ElectricalConnection` and `ControlConnection` relationships are not automatically copied.
5. Internal connections may be preserved only when their semantics and ownership are unambiguous and both endpoints belong to the copied scope.
6. Ambiguous cases must produce explicit reconciliation findings and enter quarantine where necessary.
7. Never silently: rewrite identity based on assumptions; delete ambiguous relationships; assign ownership arbitrarily; treat uncertain reconciliation as successful.

**Detection limitation:** Do not claim that every native SketchUp Copy/Paste operation can be detected reliably. If available evidence cannot distinguish an original object from a copy, the system must preserve uncertainty rather than claim guaranteed duplicate detection. Do not invent new UUID namespace or cross-copy deduplication guarantees.

Compatibility preserved with ADR-017, Q-12, Q-17 and ADR-022 identity semantics (no ADR-024 document is present in the repository, so no ADR-024 decision is changed); Q-24/ADR-016/ADR-017 remain unchanged. Formal ADR lifecycle remains **PROPOSED — OWNER-APPROVED ARCHITECTURAL DIRECTION**; implementation/validation is not complete.

**Remaining implementation and validation gates:** controlled native SketchUp Copy/Paste tests; nested groups and component instances; repeated and nested copy operations; internal versus external connection handling; Undo/Redo behavior; ambiguous identity reconciliation; Save/reopen and recovery behavior; Windows/macOS compatibility; copy-set boundary UI, circuit/controlled-circuit mapping policy, partial/orphan handling and idempotency/retry details above remain implementation/validation gates. Existing UNVERIFIED hypotheses above remain UNVERIFIED; no guaranteed duplicate detection is claimed. Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) remains the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED. Phase 1 has NOT started.
