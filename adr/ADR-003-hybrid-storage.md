# ADR-003: Hybrid Storage

- Status: Accepted as user requirement
- Context: Project must live in SKP and also be portable.
- Decision: SKP is the authoritative current project; JSON is a portable snapshot/export/backup.
- Rationale: Project travels with SketchUp model while remaining interoperable.
- Consequences: Revision metadata, conflict detection, atomic JSON writes and backup-before-restore are mandatory.
- Consolidation (Phase 0.7): SKP is authoritative; external file writes are performed only outside SketchUp Operations; sync state machine (SYNCED/SKP_DIRTY/EXPORTING/SYNC_ERROR), tombstones and canonical content_hash are defined in storage_spec.md and Q-13–Q-15/Q-25.
