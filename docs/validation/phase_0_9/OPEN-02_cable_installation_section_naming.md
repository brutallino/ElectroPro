# OPEN-02 — CableInstallationSection Naming

- Status: **OPEN / DECISION PROPOSED — naming requires owner approval before schema freeze / Phase 2**
- Priority: **Low**
- Related: ADR-015 (Accepted), Q-05, `data_model.md` §6/§7, `api_contracts.md` CableService, INV-19/INV-20
- Do not rename existing schema/API identifiers in Phase 0.9; working name remains `CableInstallationSection`.

## 1. What entity is being named

The entity describes a **contiguous physical installation section of one CableRun along a Route** for which an installation method and optional containment (ConduitRun) are defined. It is not:
- `Route` — logical route graph/path;
- `Segment` — logical route segment belonging to one Route between Nodes;
- `CableRun` — physical cable as a whole;
- `ConduitRun` — physical containment as a whole;
- `RouteSpan` — value object (route_uuid + start/end segment/offset), used by ConduitRun and this section.

Required properties (working contract): `entity_uuid`, `cable_run_uuid`, `route_uuid`, `route_span`, `conduit_run_uuid` (nullable = unenclosed), `installation_method` (`conduit | cable_channel | embedded | open | surface | other`), `properties`.

Facts driving naming:
- one CableRun may cross multiple Route Segments;
- installation method can change along a CableRun;
- part of a CableRun can be without conduit/enclosure (`conduit_run_uuid` nullable);
- one ConduitRun can contain multiple CableRuns;
- boundaries of Route/Segment/CableRun/ConduitRun/sections need not match;
- one section belongs to one CableRun and one Route; spans may be partial (`RouteSpan`).

## 2. Candidate names and semantic differences

| Candidate | Pros | Cons / ambiguity | Assessment |
|---|---|---|---|
| `CableInstallationSection` (current working name) | Accurately conveys installation section of cable; independent of conduit; covers method changes/unenclosed; already in all specs/docs | Long; “installation” might sound like process not physical section; translation consistency needed | **Recommended default to retain** pending owner decision |
| `CableLayingSection` | Emphasizes physical laying method; covers unenclosed/conduit; concise | “laying” may be less familiar in English technical/catalog vocabulary; translation RU/UK needs consistent term | Strong alternative |
| `CableRunSection` | Short; directly tied to CableRun | Collides conceptually with `Segment` of Route; does not say it is physical/installation; might be mistaken for subdivision of CableRun length only | Not preferred |
| `CablePlacementSection` | Focus on placement/installation; method-neutral | “placement” often means device placement on wall/floor; ambiguous in SketchUp/UI context | Not preferred |
| `CableRoutingSection` | Relates to route | Conflicts with logical `Route`/Routing module; could imply graph segment | Reject |
| `CableSpan` / `CableRunSpan` | Short, geometric | Collides with `RouteSpan` value object; suggests purely geometric interval, not installation method | Not preferred |
| `CableContainmentSection` | Emphasizes conduit/enclosure | Wrong when `conduit_run_uuid=null` (open/embedded); excludes unenclosed sections | Reject |
| `InstallationSection` | Generic glossary term | Too broad (could be conduit/device installation); not cable-specific | Not preferred |
| `CableInstallationSegment` | Familiar “segment” | Conflicts with Routing `Segment`; boundaries explicitly need not align with Route Segment | Reject |

### Semantic distinctions to keep in glossary/UI
- **Route**: logical ordered path graph (Nodes/Segments).
- **Segment**: logical edge in one Route between Nodes.
- **RouteSpan**: value object identifying partial start/end range on a Route/Segment.
- **CableRun**: physical cable (whole); may cross several sections/conduits; max one Circuit.
- **ConduitRun**: physical conduit/pipe/cable channel (whole); has RouteSpans; may contain several CableRuns.
- **CableInstallationSection**: physical installation segment of one CableRun on one Route with method/optional ConduitRun; many per CableRun; boundaries can split inside Segments.
- **ConduitRun ↔ CableRun**: N:M via CableInstallationSection; no global CableRun→ConduitRun link.

## 3. Recommendation for translations

If `CableInstallationSection` is retained:
- RU: «Участок прокладки кабеля» (working glossary; not an internal ID);
- UK: «Ділянка прокладання кабелю»;
- EN: “Cable installation section”.
`installation_method` remains internal enum (`conduit`, `cable_channel`, `embedded`, `open`, `surface`, `other`) and is not translated as code; UI labels localize.

## 4. Decision required

Owner should confirm **before schema freeze/Phase 2** (Q-05 working name):
1. Retain `CableInstallationSection` as approved term (recommended default unless owner prefers shorter `CableLayingSection`).
2. If renamed: decide migration of schema/API method names (`cable.create_installation_section`, etc.) and `schema_version`; do not silently rename in code/docs before approval.
3. Confirm translation glossary terms for ru/uk/en and ensure UI doesn’t confuse with logical `Segment`/`RouteSpan`.

No ADR change is required if the working name is retained as a documented architectural term; if owner wants a new ADR term, add via owner-approved ADR. Status: **OPEN/DEFERRED**, low priority; **does not block Phase 1**, blocks schema freeze/Phase 2 naming only.
