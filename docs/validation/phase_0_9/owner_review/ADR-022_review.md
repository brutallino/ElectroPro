# Owner Review — ADR-022 (Proposal): Project Identity and Geometry Reference Recovery

- Status: **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27** (D022-01…D022-06 approved/deferred as recorded below; ADR-022 lifecycle remains Proposed/not formally Accepted; implementation and validation gates remain; Phase 1 not started)
- Related: ADR-004/ADR-006/ADR-008, Q-10/Q-13/Q-14/Q-24, INV-01/02/30; `data_model.md` §2/§11; `geometry_spec.md` §2/§4; ADR-019/ADR-021; Q-17 baseline confirmed 2026-12-27
- Baseline proposal: `docs/validation/phase_0_9/identity_and_project_uuid.md`, `proposed_adrs/ADR-022_proposal.md`
- Owner decision record: [OWNER_DECISION_SESSION.md](OWNER_DECISION_SESSION.md) and [owner_decision_checklist.md](owner_decision_checklist.md) (D022-01…D022-06; Q-17; 2026-12-27)

## 1. Исходная проблема и подтверждённое направление

**Owner decision (2026-12-27): architectural direction approved (D022-01…D022-06).** `project_uuid` is the sole logical project identity; `model.guid` is diagnostic only (not authority); `persistent_id` and `instance_path` are geometry locators only. Save As continuation preserves `project_uuid`; explicit Fork creates a new identity; one-writer/conflict/no automatic merge; explicit GeometryReference recovery/quarantine; backup-first/no auto-import/overwrite/merge; **`storage_document_uuid` deferred (D022-06) and not required for Phase 1**; Q-17 baseline `(project_uuid, request_id)` confirmed with no namespace extension. Implementation/validation gates remain; formal ADR lifecycle remains Proposed/not formally Accepted.

Phase 0.8 Windows 2027 (`27.0.267`, Ruby `3.4.9`) evidence:
- **VERIFIED:** `model.guid` меняется после close/reopen (`c2a0e202-… → 92d574c4-…` P-04 run4) и после Save As (`92d574c4-… → 6318a1c1-…`; также run2 и P-09 Save As);
- **VERIFIED:** `persistent_id` lookup 1000/1000 за 0.098 с; `find_entity_by_persistent_id` доступен; persistent_id сохранился после save/reopen, Save As и delete+Undo; nested `instance_path` `["P04_Root","P04_Nested"]` разрешён после reopen;
- **VERIFIED:** copy/paste Group `P04_Root` дублирует 1000 `entity_uuid` attrs (OPEN-09); `persistent_id`/path копий отличаются;
- **PARTIALLY VERIFIED:** normal Save (same path) `model.guid`; creation new SKP vs template guid; copy objects `model.guid`;
- **UNVERIFIED:** filesystem copy SKP + open; backup `.skb` restore; cross-version open; normal Save; macOS; native ComponentInstance copy/paste.

Официальная документация Ruby API (ruby.sketchup.com/Sketchup/Model.html, accessed 2026-12-26) описывает `model.guid` как GUID модели, но не гарантирует стабильность при Save As/reopen; наши тесты показывают нестабильность в проверенных Windows 2027 сценариях.

## 2. Owner-approved architectural direction (D022-01…D022-06, 2026-12-27)

1. `project_uuid`: создаётся один раз `ProjectService`; хранится в SKP `ElectroPro_Data` manifest + `ElectroPro_Root` attrs + JSON manifest/records. Никогда не выводится из `model.guid`/пути/persistent_id. Save As continuation сохраняет project_uuid; fork/new project — только явной командой/owner policy; никакого silent rewrite.
2. `model.guid`: только diagnostic (logs, conflict UI, optional `GeometryReference.model_guid` warning); не identity/sync key; mismatch alone не инвалидирует geometry/не удаляет данные.
3. `persistent_id`/`instance_path`: geometry locators only; `GeometryReference` содержит entity_uuid/type/geometry_role/model_guid(diagnostic)/persistent_id/instance_path/transform/geometry_version; валидация по UUID/типу/роли/project/root marker; поиск быстрый, но не идентичность.
4. Clone/continuation detection: project_uuid + SKP manifest content_hash/last_saved_revision + sidecar path/journal/model.guid diagnostics; same project_uuid в разных файлах/вкладках — one-writer/conflict/read-only prompt, не auto-sync/merge/identity rewrite (D022-03). **Owner decision D022-06 (2026-12-27): `storage_document_uuid` is deferred and not required for Phase 1;** without it, use conservative conflict prompt; `storage_document_uuid` will not be generated/used as identity or Q-17 key in Phase 1; future adoption requires separate Owner decision.
5. Recovery: scan по UUID markers/root marker; match/update persistent_id/instance_path/transform; rebuild missing geometry projection from domain via explicit command; orphan/duplicate UUID per ADR-021; missing/corrupt project_uuid → stop + explicit recovery from JSON snapshot/backup (backup/validation), no auto-import; never choose by larger revision (Q-14).
6. Required experiments remain validation gates: normal Save guid, filesystem copy, backup restore, cross-version, Windows/macOS, controlled ComponentInstance copy, multi-tab conflict, Save As journal/path. They do not reopen the approved architectural directions; experiments must complete before corresponding claims/implementation guarantees.

## 3. `storage_document_uuid` (Owner decision D022-06, 2026-12-27: DEFERRED — not required for Phase 1; retained for future separate decision)

### 3.1 Назначение и границы
- `storage_document_uuid` would be an **operational**, non-domain identifier of physical SKP document/file lineage if separately adopted later. It is not `project_uuid`, `entity_uuid`, `model.guid`, or `persistent_id`; if later adopted it must be excluded from domain records/content_hash and never change `project_uuid`. **Owner decision D022-06: deferred; no storage_document_uuid behavior is active in Phase 1 and it is not required for Phase 1.**
- Предлагаемые свойства: генерируется при создании нового SKP/проекта; сохраняется при normal Save; сохраняется/копируется при filesystem copy (так как копируется файл); Save As — политика (см. таблицу); backup restore — политика; используется для обнаружения клонов/duplicate document и связи с sidecar/journal/lock; хранится в SKP manifest (`ElectroPro_Sync`/manifest) и sidecar service metadata; не является authority для project identity.
- Ограничение (только возможный будущий механизм при отдельном Owner approval; D022-06 deferred, Phase 1 не использует): если SKP копируется средствами ОС, `storage_document_uuid` копируется вместе с файлом; это могло бы помочь обнаружить, что два файла имеют одинаковый document id; если sidecar/journal отсутствует, всё равно можно сравнить с известным project_uuid/hash при наличии; 100% обнаружение клона по одному SKP невозможно, если копия и оригинал имеют одинаковые project_uuid/storage_document_uuid и нет sidecar/истории — тогда conflict prompt/Save As policy.

### 3.2 Conditional scenario analysis (NOT active policy; D022-06 deferred)

**D022-06 deferred this entire operational-ID design for Phase 1.** The scenario table below is retained as conditional analysis for a future separate Owner decision; it is **not current behavior**, must not be implemented by default, and does not change `project_uuid`, `model.guid`, `persistent_id`, geometry locators, or Q-17 baseline.

| Сценарий | `project_uuid` | `storage_document_uuid` (proposal) | `model.guid` (SketchUp) | `persistent_id`/`instance_path` | Ожидаемое поведение |
|---|---|---|---|---|---|
| Новый проект (new SKP) | новый UUID v4, генерируется ProjectService | новый UUID v4 | новое значение (если новое model); **не проверено сравнение** | новые geometry refs; persistent_id назначаются моделью | Создать manifest/root/project_uuid/journal; storage_document_uuid регистрирует документ; model.guid только diagnostic |
| Обычное сохранение (same path) | не меняется | не меняется | нормальное Save — **UNVERIFIED** (может меняться/не меняться; измерить) | persistent_id сохраняются в P-04 save/reopen; нормальное save отдельно не проверено | project/document UUID неизменны; saved_at/revision checkpoint только после успешного save; JSON snapshot не автоимпортируется |
| Save As (continuation логического проекта) | **сохраняется** (same logical project) | **рекомендация: новый UUID** (новый физический файл/новая lineage branch) — owner decision: alternative preserve lineage | **изменяется VERIFIED** (P-04/P-09) | P-04 Save As: 1000/1000 persistent_id lookup PASS; instance_path preserved | Создать/скопировать service journal для нового файла (ADR-019); новый storage_document_uuid; не делить mutable journal; сохранить project_uuid; revision/journal checkpoint; conflict если новый path уже занят |
| Копирование SKP через ФС | не меняется (копия содержит тот же project_uuid) | **копируется вместе с файлом** (одинаковый document id) — только conditional future analysis if separately adopted after Owner approval; D022-06 deferred/not active Phase 1 | при открытии может измениться — **UNVERIFIED** | geometry refs могут оставаться валидными в копии (persistent_id в файле); **UNVERIFIED** | В Phase 1: conservative conflict detection по project_uuid/path/sidecar/content_hash/model.guid; `storage_document_uuid`-based detection — только possible future mechanism requiring separate Owner approval; если sidecar отсутствует — `RECOVERY_REQUIRED`/conflict; **не** auto-sync/merge; предложить открыть как копию/новый project? Никогда не менять project_uuid автоматически |
| Создание нового проекта из существующего (explicit “New project from template/copy”) | **новый project_uuid** (явная команда); никакого reuse | новый UUID | новое (новый SKP/model); **UNVERIFIED** | новые entity UUIDs для доменных сущностей (или explicit clone mapping if owner wants; не silently reusing UUIDs) | Новая project identity; копирование каталога/настроек допустимо, но domain records получают новые UUID; no shared journal/lock; backup/source не изменяются |
| Восстановление из backup (`.skb`/JSON snapshot restore) | **сохраняется** для того же проекта (restore, не fork) | restore в тот же физический файл: тот же document UUID; restore как новый файл: политика (new UUID recommended / explicit) | может измениться; **UNVERIFIED** | persistent_id/instance_path после restore — **UNVERIFIED**; geometry rebuild via refs | Явная команда restore с проверкой project_uuid/schema/revision/hash/backup текущего состояния; новая revision/operation journal (ADR-019); никогда не auto-import; JSON restore в SKP через control transaction; saved_at не обновляется только фактом JSON restore |
| Открытие двух копий одного проекта (2 tabs/process) | одинаковый project_uuid | одинаковый (если ФС-копия) или разные (если Save As/new lineage) | может отличаться/неизвестно | geometry refs локальны файлу | Только один writer/journal owner; второй — read-only/`SYNC_ERROR`/conflict prompt; никогда не общий mutable journal/counter; блокировка/owner lock; owner решает continue/cancel/fork |
| Импорт JSON в другой проект | JSON project_uuid ≠ SKP project_uuid (типично) | документ не меняется | не меняется | geometry refs целевого SKP | **Запрещено автоматически** (Q-14): reject/structured error `PROJECT_UUID_MISMATCH`; явный import только как restore/copy с backup и созданием/revision/new UUID mapping per owner policy; не смешивать records разных project_uuid |

### 3.3 Рекомендации
- Принять `project_uuid` как единственную логическую идентичность; не использовать `model.guid` как identity/ключ синхронизации.
- **Owner decision D022-06 (2026-12-27): DEFER `storage_document_uuid`; not required for Phase 1.** Do not implement it by default or include it in a namespace/identity key. For Phase 1 project identity uses `project_uuid` + conservative conflict prompt via sidecar/path/hash/model.guid diagnostic; future adoption would require separate Owner Approval and exact Save As/copy/restore/hash policy.
- Save As: **Owner-approved D022-02:** `project_uuid` preserved for logical continuation; explicit Fork creates new `project_uuid`; no automatic identity rewrite; model.guid diagnostic; journal copy/new per ADR-019; `storage_document_uuid` policy deferred with the ID.
- Файловая копия/дубликат: в Phase 1 используются только консервативные conflict-сигналы по `project_uuid`/path/sidecar/content_hash/`model.guid` diagnostic; `storage_document_uuid`-based detection is **not active/adopted** and is only a possible future mechanism requiring separate Owner approval (D022-06). Не auto-sync/merge; явное решение пользователя; explicit Fork/new project создаёт новый `project_uuid` (entity UUID mapping policy/tests remain gates).
- Backup restore: project_uuid сохраняется; restore всегда explicit, backup-first, new revision/journal; no silent restore/merge; JSON import mismatch reject.

## 4. Обязательные инварианты

- `project_uuid` неизменен в пределах logical project; все записи/ссылки принадлежат одному project_uuid; never derive from model.guid/path/persistent_id.
- `model.guid` never used as identity/sync/reference validity criterion; its change does not delete domain/geometry data.
- GeometryReference validity by entity_uuid+type+role+project/root marker; persistent_id/instance_path only locators; recovery/rebuild never changes entity UUID/tombstones silently.
- Same project_uuid in multiple files/tabs: no automatic merge/import/overwrite; conflict resolution explicit; one writer/journal lock.
- `storage_document_uuid` (deferred D022-06/not required Phase 1): if separately adopted later, operational only, never changes project_uuid, excluded from domain hash, stored per approved storage contract; current Phase 1 does not depend on it.
- Backup/restore/import: explicit command + validation + backup; revision never decreases; no auto-import (Q-14/Q-15).

## 5. Альтернативы

- Использовать `model.guid` как project_uuid: rejected (verified instability; Q-10).
- Использовать persistent_id/имя файла как identity: rejected (INV-01/Q-10).
- **Defer storage_document_uuid (Owner decision D022-06 for 2026-12-27):** project_uuid + conflict prompt via sidecar/path/hash/project_uuid/model.guid; weaker clone detection but less metadata/complexity; not required Phase 1. This is the approved current position.
- Introduce storage_document_uuid later only after separate Owner Approval: possible lineage/lock correlation, but requires manifest/sidecar migration and Save As/copy/restore/import rules; does not solve locally indistinguishable complete copies and never changes project_uuid/domain semantics.
- Автоматически менять project_uuid при копировании файла: rejected (нельзя отличить copy/Save As автоматически; ломает ссылки/историю).

## 6. Последствия и риски

- Плюсы: стабильная логическая identity; корректное различение Save As/reopen/копий; recovery geometry refs; avoidance false sync; явные conflict flows.
- Минусы/риски: operational `storage_document_uuid` увеличивает storage metadata и требует миграции; detection всё ещё не абсолютна без sidecar; multi-tab locking/OS behavior; backup restore/cross-version/save guid unverified; copy/paste attrs duplicate UUID (OPEN-09); user confusion при копиях; JSON import mismatch handling/UX.
- API limitations: `model.guid` unstable; `persistent_id` may change on rebuild/copy; SketchUp MDI tabs and opening same file twice; no atomic file lock/Save As hook; save observers/saved_at unverified; macOS/2024 unverified.

## 7. Совместимость с Q-01…Q-25 и ADR-015…ADR-018

- Q-10/Q-16: identifier separation preserved; no API/domain field mixing.
- Q-13/Q-14: JSON project_uuid/schema/revision/hash conflict rules preserved; no auto-import; same project_uuid different files conflict.
- Q-15/Q-25: no file writes inside Operation; revision/updated_at/saved_at semantics via ADR-019; model.guid not used.
- Q-24: geometry refs/reconciliation/no silent deletion preserved; recovery uses markers/UUID; no duplicate/delete silent.
- ADR-004/006/008: UUID identity/SKP primary/geometry isolation preserved; ADR-015…ADR-018 domain semantics untouched.

## 8. Непроверенные гипотезы (требуют тестов)

- normal Save `model.guid`; new SKP vs template guid; copy SKP filesystem then open; restore `.skb`; JSON restore; cross-version 2024/2027; macOS.
- controlled native ComponentInstance copy/paste attributes and model.guid; multi-tab same project open/locking; storage_document_uuid behavior (if adopted) across Save As/copy/restore.
- Save As journal/sidecar copy and saved_at observers; persistent_id stability across restore/rebuild/version; `find_entity_by_persistent_id` fallback if IDs changed.
- `project_uuid` missing/corrupt recovery; JSON import into another project explicit UX.

## 9. Owner decisions recorded — 2026-12-27

The Owner approved all recommendations from the ADR-019 / ADR-022 / Q-17 Owner Decision Session. Architectural direction is approved; implementation and validation are not complete; formal ADR document lifecycle remains Proposed/not formally Accepted; Phase 1 not started.

| Decision ID | Owner-approved architectural direction | Remaining implementation/validation gates |
|---|---|---|
| **D022-01** | **`project_uuid` is the sole logical project identity** stored in SKP manifest/root + JSON; `model.guid` diagnostic only; `persistent_id`/`instance_path` geometry locators only; never derive identity from model.guid/path/persistent_id. | Manifest/root validation, normal-Save/fs-copy/backup/cross-version/macOS tests, implementation pending; no implemented guarantee claimed. |
| **D022-02** | **Save As continuation preserves `project_uuid`; explicit Fork/new logical project requires explicit operation and new `project_uuid`.** No automatic identity rewrite/merge; Fork functionality may remain disabled/deferred. | Entity-UUID migration/audit details for Fork, Save As journal/sidecar behavior, cross-version/macOS tests; disabled fork creates no claim. |
| **D022-03** | **One-writer/conflict policy; no automatic merge.** Same `project_uuid` in multiple files/tabs → one writer/journal owner, second read-only/conflict prompt/`SYNC_ERROR`; no shared mutable Journal/counter; no automatic merge/sync/import; no auto lock stealing; local lock cannot coordinate independent copies across devices/disconnected storage. | OS lock/stale-lock metadata/timeout/UI/multi-tab/macOS tests before storage release; conflict UX implementation. |
| **D022-04** | **Explicit GeometryReference recovery/quarantine; no silent deletion.** Scan/validate by UUID/type/role/project/root marker; explicit rebuild from authoritative domain via GeometryService or report/quarantine; missing/corrupt `project_uuid` triggers explicit recovery from backup/JSON snapshot (no auto-import/identity replacement); model.guid mismatch diagnostic only; never delete/duplicate/rewrite silently. | Geometry restore/rebuild tests, native edit/reconciliation, backup/restore, cross-version/macOS experiments; implementation pending. |
| **D022-05** | **Backup-first; no automatic import, overwrite, or merge.** Explicit backup/restore/import commands with validation; restore preserves logical `project_uuid` and creates new revision/Journal entry, never decreases revision; JSON import into different project rejected unless explicit approved migration/copy; `saved_at` not updated by JSON import alone. | Restore protocol/backup retention/new-file identity details/tests (`.skb`, filesystem copy, cross-version/macOS); implementation gates remain. |
| **D022-06** | **Defer `storage_document_uuid`; it is not required for Phase 1.** No storage_document_uuid generation/key/namespace behavior in Phase 1; use project_uuid + conservative conflict prompts; future adoption requires separate Owner Approval and never replaces project_uuid/domain identity or enters Q-17 key without separate approval. | Future separate decision before any adoption; conditional table/analysis retained; no current implementation or claim. |

**Q-17 cross-recorded (2026-12-27):** baseline key remains exactly `(project_uuid, request_id)`; no extension using `storage_document_uuid`, path, process identity, external registry or another namespace is approved. Copied projects without shared history: repeated request in one established authoritative history returns original recorded outcome and does not execute again; controlled ElectroPro copy/Fork follows explicit copy policy; if provenance/history ambiguity is detected, fail closed and require explicit resolution; no claim of automatic detection of all copied SKP files/copied sidecars; byte-identical copies may be indistinguishable; no silent replay/execution/merge/identity rewrite/ownership steal or lock stealing when conflict detected.

**Unresolved implementation/validation questions (not reopened architecture choices):** normal Save `model.guid`, filesystem copy/open, `.skb`/JSON restore, cross-version/SketchUp 2024/macOS, multi-tab locking, native ComponentInstance copy/paste, storage_document_uuid future policy, fork entity-UUID migration, conflict UX/error codes; all remain UNVERIFIED/implementation gates where applicable.
