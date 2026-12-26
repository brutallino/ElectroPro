# Bridge Sequence (Phase 0.7 Consolidated)

```mermaid
sequenceDiagram
  autonumber
  participant UI as HtmlDialog JS
  participant Bridge as Ruby Bridge
  participant Queue as Mutation Queue / Idempotency Journal
  participant App as Application Service Command
  participant Domain as Domain / Repositories
  participant Geo as GeometryService (internal)
  participant SU as SketchUp Model
  participant Store as StorageService / External Snapshot

  UI->>Bridge: Request {api_version, request_id, method, payload}
  Bridge->>Bridge: Validate envelope, api_version, allowlist, payload schema
  alt Invalid envelope/payload
    Bridge-->>UI: Response error {request_id, code, message, details} (no mutation)
  else Valid request
    alt Mutating command
      Bridge->>Queue: Check (project_uuid, request_id)
      alt Duplicate pending/running
        Queue-->>Bridge: In-progress
        Bridge-->>UI: Response error API_REQUEST_IN_PROGRESS (same request_id)
      else Completed/replayed
        Queue-->>Bridge: Stored response
        Bridge-->>UI: Same response (no re-execution)
      else New command
        Queue->>Queue: Enqueue sequentially
        Bridge->>App: Dispatch command
        App->>Domain: Validate ownership and domain invariants
        alt Domain validation error
          App-->>Bridge: Structured error
          Bridge-->>UI: Response error {request_id, code, message, details}
        else Valid
          App->>SU: start_operation (single operation; no nesting)
          App->>Domain: Apply entity changes, tombstones, updated_at, revision+1
          Domain->>Geo: Rebuild/update geometry projection inside operation
          Geo->>SU: Modify geometry / attributes / ElectroPro_Root
          alt Exception during operation
            App->>SU: abort_operation
            App->>Domain: Roll back logical changes; no new revision
            App-->>Bridge: Structured error
            Bridge-->>UI: Response error {request_id, code, message, details}
          else Success
            App->>SU: commit_operation
            App->>Queue: Store request_id response in idempotency journal (service metadata; not domain revision)
            App-->>Bridge: Result (data + meta.revision)
            Bridge-->>UI: Response success {request_id, success:true, data, error:null}
            Bridge-->>UI: Event project.revision_changed (and entity event)
            opt Explicit persistence/export requested
              App->>Store: After operation completion: write snapshot/backup
              Store-->>App: Success or failure
              alt External write failure
                App->>SU: Set sync state SKP_DIRTY or SYNC_ERROR (service metadata, no user revision)
                App-->>UI: Event sync.state_changed / error event
              end
            end
          end
        end
      end
    else Query command
      Bridge->>App: Dispatch read-only query
      App->>Domain: Read projection / calculations / DRC
      App-->>Bridge: Result
      Bridge-->>UI: Response success (no model mutation)
    end
  end
```

## Примечания

- `request_id` присутствует в request, response и событиях, где применимо; `api_version` независима от `schema_version` данных.
- Внешние файловые операции (JSON snapshot, backup, export) выполняются только **после** завершения/commit SketchUp Operation (Q-15). Ошибка внешней записи не откатывает SKP и не требует повторного выполнения пользовательской команды.
- Идемпотентность: повтор уже завершённого `request_id` возвращает сохранённый response; повтор во время выполнения не запускает команду заново. Журнал ограничен LRU/TTL и не входит в доменную ревизию/content_hash.
- Долгие операции имеют состояния `pending`, `running`, `completed`, `failed`; progress передаётся событиями. Timeout на JS не отменяет начатую Ruby Operation; retry использует тот же `request_id`.
- Undo/Redo согласованно восстанавливает доменные данные и геометрию и создаёт новую проектную ревизию; механизм обнаружения/сохранения монотонности требует проверки в SketchUp API (RISK-03/RISK-04, P-03/P-07).
- Все мутации проходят через владельческие Application Services (Q-18); GeometryService/Geometry Adapter не открывает вложенные операции и не является публичным mutation endpoint для JS.
- Ошибки возвращаются в едином формате `{code, message, details}`; `code` — стабильный идентификатор из каталога, `message` локализуется (`ru`/`uk`/`en`, fallback EN).
