# OPEN-04 — Monotonic Revision with Undo/Redo

- Status: **DIRECTION APPROVED 2026-12-27 — OWNER-APPROVED ARCHITECTURAL DIRECTION (ADR-019 D019-01…D019-08); OPEN item NOT resolved — implementation/validation/experiments gates remain; formal ADR lifecycle remains Proposed/not formally Accepted; Phase 1 not started.** **OWNER-APPROVED ARCHITECTURAL / PHASE SCOPE DECISIONS — 2026-12-27 (D-P1-01…D-P1-08):** temporary Windows-only development baseline (D-P1-01); limited initial Phase 1 scope excludes Revision/Journal/Undo-Redo (D-P1-02) until E-04/G-A2/G-B/G-C gates pass (D-P1-08, no implicit waivers); Phase 1 has NOT started.
- Priority: **Critical**
- Phase: 0.9 (architecture analysis; no production implementation)
- Related requirements: Q-11, Q-15, Q-17, Q-25; INV-26, INV-27; `storage_spec.md` §4–5; `api_contracts.md` §6–7; `bridge_spec.md` §5.1; ADR-011 proposal context
- Evidence baseline: Phase 0.8 Windows 2027 run2 (`P-03`, `P-07`, `P-05`, `P-08`), official Ruby API docs (accessed 2026-12-26), no macOS/2024 evidence

## 1. Problem and requirements

P-03 confirmed that `revision` stored in a SketchUp `AttributeDictionary` is rolled back by SketchUp Undo. Q-11/Q-25 require that `Project.revision` is monotonic and never decreases; every successful mutating user operation **including Undo and Redo** creates a new revision; `updated_at` changes on successful mutating operations; opening/viewing does not increase revision; observers must not create revisions themselves. Q-15 forbids external file writes inside a SketchUp Operation; Q-17 requires a mutation queue and idempotency journal that is not rolled back by domain Undo/Redo. ADR-011 currently requires one SketchUp Operation per user command.

The chosen mechanism must preserve:
- SKP remains authoritative for project content (SKP model data, attributes, geometry);
- JSON remains a portable snapshot (`manifest.json` + domain files/chunks), never a second authority;
- no external file write inside `start_operation`/operation;
- no silent revision decrease or silent conflict resolution;
- native SketchUp Undo/Redo remains available to the user;
- no decisions hidden in prototype code; architectural direction approved 2026-12-27 (D019-01…D019-08) with implementation/validation gates/deferred details remaining; no production implementation started.

## 2. Verified evidence and uncertain API behavior

### 2.1 VERIFIED — Windows x64, SketchUp Pro 2027 `27.0.267`, Ruby `3.4.9`

| Observation | Evidence |
|---|---|
| `revision` stored in `ElectroProPrototypeP03` `AttributeDictionary` went `1 → 0` on `Sketchup.undo`; clean pair `10 → 3 → 10` | `P-03_operations/20261226T205304Z_x64-mswin64_140/result.json`: `undo_redo_scenario`, `clean_undo_redo` |
| New operation after Undo cleared Redo; Redo did not restore the old group/revision | `P-03` `after_bump` / `after_redo_with_bump` (`revision=2`, group absent) |
| `Sketchup.undo` and `Sketchup.redo` executed synchronously in one Ruby call; 100 cycles had 0 failures | `P-03` `undo_action: {method: "Sketchup.undo"}`, `cycles.failures_count=0` |
| `Sketchup.send_action('editUndo:')`/`editRedo:` were asynchronous in run1 and unsuitable for synchronous checks | Phase 0.8 run1 P-03/P-04 evidence; fixed harness uses `Sketchup.undo/redo` |
| `ModelObserver` received `onTransactionStart`, `onTransactionCommit`, `onTransactionUndo`, `onTransactionRedo`; EntitiesObserver received element callbacks | `P-03` `observer_events`: model 416 events, entities 317; callback list includes all transaction callbacks |
| Observer classes are abstract/duck-typed: `instance_methods` exposes no callbacks, but callbacks fire when implemented | P-03/P-07 observations; Phase 0.8 reports |
| Model Undo/Redo restored geometry, UUID attributes and `persistent_id` in clean pair/delete scenarios | `P-03`, `P-04` run4, `P-07` run2 |
| External sidecar files were not affected by model Undo; model attribute did roll back | `P-05` run2: `manifest_preserved=true`, `model_attribute_after_undo=null` |

### 2.2 DOCUMENTED API (ruby.sketchup.com, accessed 2026-12-26)

- `Sketchup.undo` (`SketchUp 6.0`) and `Sketchup.redo` (`SketchUp 2021.0`) are documented as undoing/redoing the last transaction.
- `Sketchup.send_action` is documented as deprecated and asynchronous; actions include `editUndo:`, `editRedo:`.
- `Sketchup::ModelObserver#onTransactionUndo(model)` / `#onTransactionRedo(model)` are documented as invoked on transaction undo/redo (the page examples mention `Sketchup.send_action`, but our run2 confirmed direct `Sketchup.undo/redo` also triggered callbacks).
- `Sketchup::Model#start_operation`, `#commit_operation`, `#abort_operation`; observer callback signatures are duck-typed.

### 2.3 UNVERIFIED / needs an experiment

- Whether a `ModelObserver` callback may safely start a new `start_operation`, mutate attributes, or call persistence without re-entrancy/extra undo entries.
- Whether any SketchUp Ruby API gives a non-undoable model attribute (not assumed; P-03 shows ordinary model attributes are undoable).
- Behavior of `Sketchup.undo/redo` and observer callback timing/order on macOS and SketchUp 2024 (only Windows 2027 was executed).
- Behavior with multiple open model tabs (MDI 2027), file rename/Save As, crash/power loss, and journal write failures.
- Whether `UI.start_timer(0, false)` executes strictly after the current transaction/observer callback and before the next user action.
- Whether `Sketchup::Model#modified?`, `active_operation?`, or other state APIs are reliable for detecting all mutations; not tested and not assumed.

## 3. Design constraints from Q-11/Q-15/Q-17/Q-25

1. `Project.revision` is monotonic and never decreases in normal operation.
2. A successful mutating command increments revision once; abort/error does not increment.
3. Native Undo and Redo each produce a new revision/updated_at (or an explicit controlled equivalent if owner changes this; no silent change).
4. Observer callbacks may detect events but must not themselves be the authority for revision; they hand off to a controlled service.
5. File writes (journal, JSON snapshot, backup) happen only outside SketchUp Operation (Q-15).
6. Idempotency journal is keyed by `(project_uuid, request_id)` and is not rolled back by domain Undo/Redo.
7. SKP is authoritative for domain content; any external journal is service metadata that must never silently overwrite or resurrect project content.
8. `updated_at` has the same rollback problem as `revision` if stored only in an undoable model attribute; the chosen design must cover both timestamps and revision.

## 4. Options

### Option A — External Revision Journal (sidecar authority)

**Principle.** Keep the monotonic operation sequence and command journal in an external append-only service journal next to the project (`.electropro/service/revision_journal.jsonl` or similar), keyed by `project_uuid`. The SKP stores project content and a checkpoint (`manifest.last_known_revision` / `content_hash`), but the journal is the authoritative monotonic sequence for operations. `Project.revision` returned by Application/Storage is resolved from the journal. File writes are queued after the SketchUp Operation and executed outside Operation.

1. **Storage location:** external append-only JSONL in sidecar folder; in-memory counter per open project; SKP `manifest.last_known_revision` and `content_hash` as checkpoint/diagnostic only.
2. **Normal operation:** command commits in one SketchUp Operation → Application increments journal counter in memory; schedules post-commit journal flush (Q-15); response returns new revision; `updated_at` recorded in journal and, if possible, in SKP service metadata/checkpoint after commit; sync state becomes `SKP_DIRTY`.
3. **Undo:** `onTransactionUndo` detected by observer; observer only enqueues event; controlled service increments journal revision (new operation id) and schedules post-transaction flush; marks `SKP_DIRTY`; does not write files inside callback/operation. The undone domain state may have older per-entity revision stamps; journal operation revision is monotonic and records `undo_of_operation_id`.
4. **Redo:** same via `onTransactionRedo`; new revision, recorded `redo_of_operation_id`.
5. **Close SketchUp:** journal is flushed and fsynced before close where possible; if pending queue exists, close should block/warn; on reopen reconcile journal with SKP checkpoint/content_hash.
6. **Crash:** if journal lags model (crash before flush), model content is authoritative; on next open, detect via content_hash/revision mismatch and mark `SYNC_ERROR`/`RECOVERY_REQUIRED`; never reuse lower revision silently; last committed journal entry may require owner/user decision.
7. **Reopen SKP:** load journal for `project_uuid`, validate last entry/checkpoint; if journal missing/truncated: use SKP checkpoint as lower bound and record recovery finding; do not silently assume journal history exists. No automatic decrease.
8. **Save As:** new SKP path/sidecar folder; copy journal snapshot atomically to new folder and continue same `project_uuid` if user chose continuation; or mark fork/conflict if sidecar already exists; `model.guid` is not identity.
9. **Persistence error:** model commit remains valid; journal write failure sets in-memory state `SYNC_ERROR`/`SKP_DIRTY`; retry journal flush explicitly; no rollback of user command; crash before retry can lose the new revision increment → recovery conflict.
10. **Q-11/Q-15/Q-17/Q-25:** Q-11 possible with durable journal; Q-15 satisfied only if flush is strictly after Operation and not in callback; Q-17 idempotency journal can share append-only journal only if entries are independent of Undo; Q-25 `updated_at` must be journaled with revision and reconciled.
11. **Multiple open projects/tabs:** journal per `(project_uuid, canonical project path/sidecar)`; file locking/owner process record; same project opened twice must be blocked or read-only/conflict; Save As copy must not share a live journal lock.
12. **Loss/desynchronization risks:** sidecar not copied when user moves SKP alone; journal loss/corruption; crash before flush; file locking across tabs/OS; external journal diverges from SKP content; portable SKP snapshot without `.electropro`; user expects single-file SKP portability. Mitigation: embedded checkpoint + explicit recovery dialog + never silent decrease; but without journal exact monotonic history is lost.

**Evaluation.** Strongest monotonic semantics and clean separation from undoable attrs; supports idempotency journal naturally. Weakest point: an external file becomes required for exact revision authority, which tensions with “SKP is authoritative” and portable project expectations; crash window and Save As/portable copy need explicit recovery policy.

### Option B — Controlled Undo/Redo Management (application-managed undo/redo)

**Principle.** Application owns a command/undo journal and performs controlled undo/redo; either (B1) intercepts native SketchUp Undo/Redo via observers and follows them with controlled metadata reconciliation, or (B2) implements application-level inverse-command undo/redo as explicit SketchUp Operations and expects UI/commands to use it (native Ctrl+Z may still exist unless suppressed/intercepted). This option is broader than metadata: it tries to make revision a consequence of an application-controlled operation lifecycle.

1. **Storage location:** service memory plus persistent command journal (sidecar) and/or model attrs; in B2 command stack stores inverse commands and revision per entry.
2. **Normal operation:** command manager assigns revision, executes one SketchUp Operation, persists journal entry after commit; same as A for normal path.
3. **Undo (B1):** observer detects native Undo; Application records a new operation identity `undo`; because the Undo already happened, it cannot atomically combine revision increment with the original operation; if it tries to write revision into model after Undo in a new Operation, that Operation becomes another undo entry (ghost step) and can itself be undone, causing recursion. If it writes only external journal, this converges to Option A with extra complexity.
4. **Undo (B2):** application Undo executes an inverse command in a new SketchUp Operation; revision increments naturally and persists in model attrs, but native SketchUp Undo bypasses it unless disabled/intercepted; user expectations/other extensions conflict. Reviewer should treat B2 as changing UX semantics and likely violating the simple native Undo/Redo requirement without owner approval.
5. **Redo:** same dichotomy: B1 observer-based external journal; B2 explicit inverse operation stack (must handle Redo stack invalidation exactly like SketchUp).
6. **Close:** journal/command stack must be persisted; B2 must handle commands whose underlying geometry was changed natively outside app.
7. **Crash:** command journal and model can diverge; recovery needs content hash/reconciliation; B2 inverse stack may be unusable if native model changed.
8. **Reopen:** B2 can rebuild command stack only if persisted and still valid; otherwise no undo history; B1 needs journal/SKP checkpoint reconciliation.
9. **Save As:** journal/command stack must be copied/reset; Save As changes model.guid; ownership must be explicit.
10. **Persistence error:** B2 user-visible undo may work while journal fails; revision/state divergence; requires retry/recovery.
11. **Q compatibility:** B1 provides no advantage over A and complicates observer timing; B2 changes the meaning of native Undo and requires reinterpretation of Q-11/ADR-011; Q-15 still forbids file writes inside Operation; Q-17 journal independence must be designed.
12. **Multiple projects:** per-project command stacks; reentrancy/locks in model tabs; B2 especially fragile with multiple tabs and external edits.
13. **Risks:** re-entrant observer callbacks, extra undo entries, divergence from native Undo, partial undo failures, command inverse bugs, user confusion. Not recommended unless owner explicitly wants application-only undo semantics.

**Evaluation.** Gives maximal control but highest complexity/risk and conflicts with standard SketchUp Undo UX; B1 effectively reduces to Option A. Only plausible use: future explicit command-history UI layered on top of native Undo, not replacing it.

### Option C — Hybrid Revision Tracking (recommended for owner review)

**Principle (Owner-approved architectural direction 2026-12-27 — D019-01):** Explicitly separate three revision concepts:

1. **`state_revision` / content stamp:** per-record/domain state stamps stored in SKP attributes; they are allowed to be rolled back by Undo because they describe the historical state that Undo restored (they are not the monotonic operation counter). `manifest.last_saved_revision` is a checkpoint of the last successfully saved project state.
2. **`operation_revision` (`Project.revision`):** monotonic operation sequence owned by a dedicated Project/Revision Service, persisted in a durable append-only service journal (`.electropro/service/operation_journal.jsonl` or unified service journal) keyed by `project_uuid`; incremented on each committed mutating command and on each detected Undo/Redo; independent of model Undo; also records `updated_at`, operation type, source (`command`/`undo`/`redo`), `request_id`/operation id, and content-hash checkpoint.
3. **`snapshot_revision`:** revision field in JSON snapshot `manifest.json`, equal to the operation/revision at export time; `content_hash` describes domain content independently; conflicts are decided by project_uuid/schema/content_hash/explicit user choice per Q-14, never by larger revision alone.

**Storage location:** monotonic operation journal in sidecar `.electropro/` (atomic append/flush outside SketchUp Operation); SKP manifest contains `project_uuid`, `last_saved_revision`, `content_hash`, `saved_at`, and `updated_at` checkpoint; per-entity `revision` fields remain state stamps and are interpreted as “state revision at which this entity record was written”, not as the monotonic counter. `Project.revision` exposed by API is `operation_revision`.

**Normal operation:** Application Service opens one SketchUp Operation; applies domain/geometry; writes per-record state stamps and content; commits; after successful commit (outside Operation) Revision Service increments `operation_revision` and `updated_at`, appends journal entry (atomic write/fsync), sets `SKP_DIRTY`, and returns response with `meta.revision`. If journal append fails, keep higher in-memory revision and set `SYNC_ERROR`; never return a lower revision; retry explicit.

**Undo:** `ModelObserver#onTransactionUndo` (verified Windows 2027) enqueues a read-only event to the controlled controller; the controller does **not** write files or start operations inside the callback. After the Undo transaction completes (deferred via post-transaction service queue / `UI.start_timer` — timing must be verified), Revision Service increments `operation_revision`, updates `updated_at`, appends journal `{type:"undo", ...}`, and marks `SKP_DIRTY`. Per-record state stamps may reflect the restored historical state; UI/API revision remains monotonic. Redo: identical via `onTransactionRedo`. `revision` is not stored in an undoable attribute as the authority.
**Open question for owner/experiment:** whether the post-Undo hook can update `SKP` checkpoint attributes without creating an extra undo step; recommended default is **do not** write checkpoint into SKP on Undo—only update journal/`SKP_DIRTY` and persist checkpoint on next explicit save/export or a controlled post-save metadata update. This avoids ghost undo entries; SKP checkpoint lags operation journal until save, which is acceptable if journal is present; recovery rules handle journal absence.

**Close/crash/reopen:** journal append/flush is part of the post-commit/after-event path; on close pending queue must be flushed or warn; on crash, SKP content is authoritative; on reopen, compare journal tail and SKP checkpoint/content_hash; if journal is ahead of saved SKP, mark `SKP_DIRTY`/`RECOVERY_REQUIRED`; if journal missing/truncated while SKP has content, derive `base_revision` from SKP checkpoint, never decrease; mark `RECOVERY_REQUIRED` and require user/owner policy for stale journal; no auto JSON import.

**Save As:** sidecar folder changes; Revision Service writes a new service journal snapshot for new path, preserving `project_uuid` if Save As is continuation; if path already has a different journal/project, mark conflict; never share one mutable journal across two files. `model.guid` only diagnostic (P-04: changes after reopen/Save As).

**Persistence failure:** model commit not rolled back; journal/checkpoint error sets `SYNC_ERROR`; explicit `storage.retry_sync`/journal retry with same request_id; if crash loses entry, recovery conflict, never silently decrement/reuse revision. New operation can still be rejected until journal durable if policy requires strict monotonicity.

**Q compatibility:** Q-11 satisfied if journal is durable; Q-15 satisfied by strictly post-Operation writes (no writes in observer/Operation); Q-17 service journal can store idempotency records with separate section/entries not affected by Undo; Q-25 `updated_at` updated by same operation journal entry and exposed by API; state stamps/timestamps in SKP may be historical after Undo as long as API/domain projection uses operation journal + reconciliation rule. This is an **implementation/storage refinement whose architectural direction was Owner-approved 2026-12-27 (D019-01…D019-08)**, not a change to Q-11 semantics; implementation details/contract/validation gates remain.

**Multiple projects/tabs:** journal keyed by `(project_uuid, canonical project path)` with process lock/owner id; open same project twice → conflict/warning; Save As fork explicit; multiple projects independent; no single global counter.

**Risks:** journal is critical sidecar (backup/fsync/atomic append; recover from truncation); SKP moved without sidecar loses exact monotonic sequence (fallback checkpoint + recovery flag); multiple tabs/process locking; observer deferral may run after subsequent user action if not serialized—must integrate with single mutation queue; Undo while a mutation is queued must be serialized; crash window between commit and journal append; need tests on macOS/2024; implementing post-transaction hook without extra undo entry is unverified.

## 5. Comparison table

| Criterion | A External Journal | B Controlled Undo/Redo | C Hybrid |
|---|---|---|---|
| Monotonic revision across Undo/Redo | Yes if journal durable | B1 via external journal; B2 via own stack | Yes, operation journal |
| Native SketchUp Undo/Redo UX | Preserved | B1 preserved; B2 changes/suppresses | Preserved |
| Q-15 no file write inside Operation | Yes if deferred write outside callback | B1 same; B2 must enforce | Yes; must verify deferral timing |
| Q-17 idempotency independence | Can share journal | B2 coupled to command stack | Unified service journal, separate sections; no Undo rollback |
| SKP authority/portability | External journal required for exact sequence | B2 model attrs; B1 like A | SKP content authoritative; journal critical operational metadata; checkpoint/recovery |
| Crash/recovery complexity | Medium-high | B1 high; B2 very high | Medium-high with explicit recovery |
| Implementation cost | Medium | High/Very high | Medium (recommended scope) |
| Observer reliance | Detection only | Core mechanism | Detection only; no writes in callback |
| Save As/multiple tabs | Needs copy/lock policy | Fragile | Explicit copy/lock policy |
| Risk of ghost undo steps | Low | High in B1/B2 | Low if no checkpoint write on Undo |
| Owner approval status | Architectural direction approved 2026-12-27 under D019-03 for journal authority with SKP domain authority | Option B not selected (would change native Undo UX) | **Owner-approved architectural direction D019-01 (2026-12-27); validation gates remain** |

## 6. Recommendation — recorded Owner decision (2026-12-27)

Recommend **Option C — Hybrid Revision Tracking** with a durable Operation Journal owned by Project/Revision Service, separated from undoable state stamps and from JSON `snapshot_revision`; native Undo/Redo remains and is detected via `ModelObserver` (verified Windows 2027), with all journal/JSON file writes strictly deferred outside Operation. This preserves Q-11/Q-25 semantics while avoiding ghost undo steps and keeping SKP authoritative for content. Option A is a simpler fallback if owner prefers sidecar-authoritative journal with minimal model checkpoint; Option B is not recommended.

**OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27 (D019-01…D019-08):** Option C approved (D019-01); R3 explicit multi-field API envelope approved (D019-02); dual authority SKP + Journal/Ledger with durable intent and no exactly-once guarantee (D019-03); normalized statuses + fail-closed recovery when outcome/domain state uncertain, with `SYNC_ERROR` limited to known state + persistence failure and orthogonal `IDEMPOTENCY_STATE_UNKNOWN` (D019-04); preserve native Undo/Redo with best-effort detection/reconciliation, confirmed project-changing Undo/Redo requires confirmed transition + resulting domain-state change, untracked event gets new revision without fabricated original `operation_id`/native `request_id`, diagnostic/no-op no revision (D019-05); separate original idempotency outcome from current effect state and preserve tombstones (D019-06); no shared mutable Journal + one-writer/conflict policy (D019-07); remaining implementation details/persistence experiments deferred per D019-08 (`saved_at` A–E, U1–U3 clean-close `updated_at`, Journal format/retention/sequence-gap/SQLite, exact append-failure envelope/error codes, retry/effect-state/transfer details). D019-03 mandatory semantics: SKP authoritative current domain state; Journal authoritative only for recorded operational history/sequence subject to durability limits; Idempotency Ledger records original outcome not proof current effect applied; durable intent proves registration only not commit; crash after commit before durable result must not fabricate outcome; no cross-store atomic transaction/exactly-once; writes outside Operation (Q-15); native Undo/Redo not universally interceptable/blockable/deferrable/atomically coordinated. Coordinated ADR-022 D022-01…D022-06 and Q-17 baseline `(project_uuid, request_id)` only confirmed; `storage_document_uuid` deferred D022-06/not required Phase 1. Formal ADR lifecycle remains Proposed/not formally Accepted; experiments/validation gates below remain mandatory and not implemented/verified.

**Phase 1 entry decision recorded 2026-12-27 — D-P1-02 / D-P1-08:** Revision/Journal/Undo-Redo are excluded from the limited initial Phase 1 scope (architecture/module design, loader/bootstrap, basic Domain entities, UI skeleton) until **E-04 / G-A2 / G-B** (Revision/Journal Service) and **G-C** (Undo/Redo integration) gates pass; no implicit waivers; deferral is only by keeping the implementation out of scope and is not passing the gate. D-P1-08 also requires G-D/G-E and applicable validation gates before production/platform claims. These decisions do not authorize implementation or resolve OPEN-04; Phase 1 has NOT started.

### Required experiments before implementation (not executed in Phase 0.9)

1. **E-04-1:** In Windows 2027 and macOS, verify when `onTransactionUndo/Redo` fires relative to model state, whether observer can enqueue a post-transaction timer, and whether timer callback runs before next user action; verify no extra undo entry is created.
2. **E-04-2:** Verify whether `UI.start_timer(0, false)` inside observer is safe and how it behaves under modal dialogs/stress; test 100 command/undo/redo cycles with journal pending queue.
3. **E-04-3:** Simulate crash/loss of sidecar journal, truncated journal, Save As to new folder, two tabs with same project_uuid; define recovery UI/errors.
4. **E-04-4:** Confirm whether any non-undoable model metadata mechanism exists; if not, confirm the chosen design never claims SKP checkpoint is authoritative over journal.
5. **E-04-5:** Prototype idempotency journal replay after Undo/Redo and after SketchUp restart; confirm journal not rolled back.

## 7. Remaining risks

- Journal is single point of failure for strict monotonic sequence; backup/fsync/atomic append required.
- Portable SKP without `.electropro` cannot reconstruct exact operation history; need visible recovery state; Owner-approved D019-03/D019-04 fail-closed direction; exact recovery behavior/UX/tests remain gates.
- Observer timing/reentrancy on macOS/SketchUp 2024 unverified.
- Multiple tabs/processes and Save As fork semantics can corrupt journal without locking.
- `updated_at`/state stamps in model may be historical after Undo; projections must not misinterpret them as operation timestamp.
- Potential conflict with Q-14 sync state if journal ahead of saved SKP; explicit `SKP_DIRTY`/`SYNC_ERROR` transitions needed.
- Owner-approved direction D019-03/D019-07 (2026-12-27) records dual authority/durable intent and no shared mutable Journal; exact fallback/recovery behavior when sidecar is absent remains a validation/implementation gate; no exactly-once or portable-SKP-without-sidecar guarantee.

## 8. Proposed ADR

See `proposed_adrs/ADR-019_proposal.md` (status **OWNER-APPROVED ARCHITECTURAL DIRECTION — 2026-12-27**, D019-01…D019-08; formal ADR lifecycle remains Proposed/not formally Accepted; implementation/validation gates remain). No change to Q-11/Q-15/Q-17/Q-25 semantics is proposed; only the physical mechanism/storage contract for monotonic revision and service journal is proposed/pending gates. R3 envelope direction approved; exact contract/spec changes require G-A2/G-B; no implementation/validation guarantee. Required experiments E-04-1…E-04-6 and platform evidence remain mandatory; D-P1-02/D-P1-08 exclude Revision/Journal/Undo-Redo from limited initial Phase 1 scope until E-04/G-A2/G-B/G-C gates pass; Windows x64 SketchUp Pro 2027 (`27.0.267`, Ruby `3.4.9`) is the only verified baseline; Windows 2024/2025/2026 and macOS remain UNVERIFIED; Phase 1 has NOT started.
