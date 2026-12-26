# ADR-007: JSON Exchange

- Status: Accepted as user requirement
- Decision: JSON is used for portable snapshots, backup, import/export and integrations.
- Consequences: Versioned schema, migrations, canonical serialization and atomic writes.
- Consolidation (Phase 0.7): JSON is a portable snapshot split into manifest.json and domain files/chunks; schema_version, revision, content_hash, timestamp, atomic temp→validation→rename and explicit migrations are mandatory (Q-13, storage_spec.md).
