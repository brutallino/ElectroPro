# Ruby ↔ JavaScript Bridge

Версия: Phase 0.7 consolidated (Q-10, Q-16, Q-17). Транспорт использует единый API envelope из `api_contracts.md`.

## 1. Общие правила

- Ruby — единственная сторона, которая изменяет SketchUp model.
- JavaScript отвечает за UI и отправляет команды; JS не изменяет SketchUp Model напрямую.
- Все mutations проходят через Ruby Application Services.
- Все входящие payload валидируются Ruby по схеме метода.
- Каждому запросу присваивается `request_id`; ответ/ошибка содержат тот же `request_id`.
- Ruby-объекты не передаются напрямую в JS; используются JSON-compatible DTO.
- API version независима от `schema_version` данных и `storage_format_version`.
- События только уведомляют UI и не изменяют доменные данные.

## 2. Типы сообщений

### 2.1 Request (JS → Ruby)

```json
{
  "api_version": "1.0",
  "request_id": "f1e2d3c4-b5a6-4788-9900-112233445566",
  "method": "components.create_instance",
  "payload": {
    "project_uuid": "5f4e3d2c-1b0a-4f9e-8d7c-6b5a49382716",
    "definition_uuid": "2a1b3c4d-5e6f-4071-8293-a4b5c6d7e8f9",
    "position_mm": {"x": 1000, "y": 2000, "z": 300}
  }
}
```

Обязательные поля: `api_version`, `request_id`, `method`, `payload` (JSON object, может быть пустым `{}`). Для project-scoped методов `payload` содержит `project_uuid`, проверяемый Ruby на совпадение с открытым проектом; `project_uuid`/`entity_uuid` — доменные поля, `request_id`/`api_version` — API-поля.

### 2.2 Response (Ruby → JS)

Успех:

```json
{
  "api_version": "1.0",
  "request_id": "f1e2d3c4-b5a6-4788-9900-112233445566",
  "success": true,
  "data": {"entity_uuid": "7c8f2b1e-3a4d-4e5f-9a10-112233445566"},
  "error": null,
  "meta": {"revision": 15}
}
```

Ошибка:

```json
{
  "api_version": "1.0",
  "request_id": "f1e2d3c4-b5a6-4788-9900-112233445566",
  "success": false,
  "data": null,
  "error": {
    "code": "DOMAIN_INVARIANT_VIOLATION",
    "message": "ComponentInstance cannot reference a missing Space.",
    "details": {
      "message_key": "errors.domain.invariant_violation",
      "parameters": {"field": "space_uuid"},
      "entity_uuid": "7c8f2b1e-3a4d-4e5f-9a10-112233445566",
      "severity": "error"
    }
  },
  "meta": {"revision": 15}
}
```

Правила:
- `success=true` → `data` заполнен, `error=null`.
- `success=false` → `data=null`, `error` содержит `{code, message, details}`.
- `code` — стабильный код из единого каталога ошибок, не переводится; `message` — локализованный текст с fallback EN; `details` — структурированные данные для UI/логов.
- `meta` содержит `revision` (и при необходимости другую несекретную мета-информацию); для ошибок валидации без проекта ревизия может быть `null`.
- Ошибка валидации/неизвестный метод/неподдерживаемая версия также возвращаются этим envelope с тем же `request_id`, если он был извлечён; иначе `request_id` может быть `null` только в аварийном случае неподдерживаемого envelope.

### 2.3 Event (Ruby → JS)

```json
{
  "api_version": "1.0",
  "name": "project.revision_changed",
  "payload": {
    "project_uuid": "uuid",
    "revision": 16,
    "updated_at": "2026-12-26T10:10:00Z"
  }
}
```

Примеры событий:
- `project.revision_changed`
- `component_instance.created`, `component_instance.updated`, `component_instance.deleted`
- `route.updated`, `cable_run.updated`
- `calculation.invalidated`
- `drc.completed`
- `sync.state_changed`
- `operation.progress`, `operation.completed`, `operation.failed`

Событие не заменяет ответ на конкретный request; correlation выполняется через `request_id` в payload/text событий, где применимо.

## 3. Версионирование

- `api_version` — версия протокола/envelope и каталога методов; независима от `schema_version` доменных данных.
- Несовместимое изменение envelope/методов увеличивает `api_version`. Ruby проверяет поддерживаемую версию и возвращает `API_UNSUPPORTED_VERSION` при несовместимости.
- Новые необязательные поля envelope допустимы в рамках обратной совместимости; удаление/переименование полей требует новой `api_version`.

## 4. Жизненный цикл

- При открытии HtmlDialog зарегистрировать callbacks и отправить UI информацию о `api_version` (health/handshake через обычный query).
- При закрытии диалога очищать listeners/ресурсы и не отправлять ответы в уничтоженный UI; незавершённые Ruby-операции не прерываются закрытием диалога, их результат/событие должно быть безопасно отброшено или доставлено после повторного открытия через query.
- Поддерживать несколько in-flight запросов по `request_id`; mutating commands выполняются последовательно (см. §5).
- Timeout/error handling на JS стороне; timeout не отменяет начатую Ruby Operation.
- Длительные операции сообщают progress через отдельные события и имеют состояния `pending`, `running`, `completed`, `failed`.

## 5. Очередь, идемпотентность, конкурентность (Q-17)

### 5.1 Mutating commands

- Каждый mutating request имеет уникальный `request_id`.
- Все mutating commands выполняются последовательно через единую очередь Ruby/Bridge.
- Повтор с тем же `request_id` не выполняется повторно:
  - если команда ещё `pending`/`running` — повтор не ставится в очередь; возвращается response с `success=false`, `error.code="API_REQUEST_IN_PROGRESS"`, `details.state="pending"|"running"`;
  - если команда `completed`/`failed` (завершённый результат) — возвращается сохранённый response с тем же `request_id` (replay);
  - retry использует прежний `request_id`.
- Идемпотентность проверяется по ключу `(project_uuid, request_id)`; для project-independent команд — по `request_id` в рамках сессии/bridge.
- Журнал идемпотентности ограничен LRU/TTL (по умолчанию предлагается 1000 записей / 24 часа; параметр конфигурируется и проверяется P-08). Журнал относится к служебным метаданным, не входит в доменную ревизию и `content_hash`.
- Журнал не должен откатываться доменным Undo/Redo: Undo/Redo меняет доменное состояние и создаёт новую ревизию, но не делает уже завершённый request новым; повтор завершённого `request_id` возвращает сохранённый response и не выполняется повторно. Конкретный механизм хранения журнала (SDK/служебные метаданные/сессионное хранилище) требует проверки в P-03/P-08; при выборе механизма должно быть подтверждено, что он не нарушает это правило.
- В пределах TTL журнал должен сохраняться при перезапуске SketchUp либо при отсутствии сохранённого журнала Bridge не должен молча выполнять повтор с тем же `request_id` (должен вернуть явную ошибку конфликта/неизвестного состояния вместо повторного выполнения); долговечность журнала проверяется в P-03/P-08.

### 5.2 Queries и конкурентность

- Query-операции не изменяют модель и могут выполняться параллельно/независимо только при отсутствии конфликтов с mutating commands и общими изменяемыми ресурсами.
- Ruby/SketchUp API исполняется в главном потоке SketchUp; bridge не предполагает потокобезопасность SketchUp Ruby API без проверки. Очередь мутаций — обязательный механизм сериализации.
- Долгие операции: `operation.progress` содержит `request_id`, `state`, `progress` (0..100 или этапы), `message_key`/`details`; `operation.completed`/`operation.failed` — итог.
- UI timeout: JS может показать timeout и предложить retry, но Ruby Operation не отменяется автоматически; отмена — только явная команда, если она поддержана методом. Retry использует тот же `request_id`.
- Несколько одновременных запросов не должны приводить к гонкам доменных сущностей: mutations сериализованы; reads, конфликтующие с mutation, ожидают/выполняются после завершения mutation.

## 6. Ошибки и диагностика

- Единый каталог `code` + `message_key` + структура `details` (см. `api_contracts.md` §3).
- В логах сохранять `request_id`, `method`, `api_version`, stack trace (без секретов и персональных данных), контекст проекта/ревизии.
- Не использовать локализованный текст `message` как идентификатор ошибки.
- Ошибки Bridge: `API_INVALID_ENVELOPE`, `API_UNSUPPORTED_VERSION`, `API_UNKNOWN_METHOD`, `API_VALIDATION_ERROR`, `API_PAYLOAD_TOO_LARGE`, `API_REQUEST_IN_PROGRESS`, `API_INTERNAL_ERROR`.

## 7. Безопасность и валидация

- Allowlist известных `method` и их схем payload.
- Проверка типов, размеров строк, диапазонов чисел, обязательных полей, UUID-формата.
- Не выполнять произвольный Ruby-код из JS.
- Не доверять UUID/идентификаторам без проверки существования, типа, tombstone-статуса и принадлежности проекту.
- Ограничить размер payload и число объектов в одном запросе; превышение → `API_PAYLOAD_TOO_LARGE`.
- Валидация `api_version` и обязательных полей до диспетчеризации.
- HTML/JS UI не получает файловых путей/секретов без необходимости.

## 8. Непроверенные технические аспекты

До выполнения P-08 все утверждения о лимитах длины `skp:`/`execute_script`, размере payload, асинхронности, порядке callback, закрытии диалога и поведении CEF на Windows/macOS имеют статус **Unverified** (RISK-14, RISK-15, RISK-20). Прототип P-08 должен подтвердить:
- рабочий размер request/response payload (минимум 100 KB, целевой 1 MB);
- UTF-8 RU/UK/EN round-trip;
- 100 последовательных запросов и 10 in-flight;
- закрытие/повторное открытие диалога во время запроса;
- progress во время долгой операции и timeout на JS.
