# Component Diagram (Phase 0.7 Consolidated)

```mermaid
flowchart TB
  subgraph P["Presentation"]
    UI[Toolbar / Commands]
    DIALOG[HtmlDialog UI<br/>Placement / Routing / Catalog / Settings / Reports]
    BRIDGEJS[JS Bridge Client<br/>request / response / event]
    UI --> DIALOG
    DIALOG --> BRIDGEJS
  end

  subgraph A["Application"]
    BRIDGE[Ruby Bridge<br/>validation • queue • idempotency • api_version]
    APPSVC[Application Services<br/>Project/Spatial/Catalog/Component/Electrical/<br/>Routing/Cable/Connection/Standards/DRC/<br/>Calculation/Documentation/Export/Storage/Localization]
    TXN[Transaction Manager<br/>one SketchUp Operation per user command]
    DRCE[DRC Engine<br/>read-only, recalculates findings]
    SYNC[Sync Coordinator<br/>SYNCED / SKP_DIRTY / EXPORTING / SYNC_ERROR]
    DOC[Documentation & Calculation Coordination]
    EXP[Export Module<br/>CSV / multi-sheet XLSX]
    L10N[LocalizationService<br/>ru / uk / en]
    BRIDGEJS --> BRIDGE
    BRIDGE --> APPSVC
    BRIDGE --> TXN
    APPSVC --> DRCE
    APPSVC --> SYNC
    APPSVC --> DOC
    APPSVC --> EXP
    APPSVC --> L10N
  end

  subgraph D["Domain (SketchUp API independent)"]
    PROJECT[Project / Revision / Timestamps / Tombstones]
    SPATIAL[Spatial<br/>Building • Floor • Zone • Space • ZoneSpace]
    CATALOG[Catalog<br/>ComponentDefinition • CatalogItem]
    COMPONENT[Component<br/>ComponentInstance + Device specialization • Terminal]
    ELECTRICAL[Electrical<br/>Circuit • ElectricalPanel • ProtectionDevice specialization<br/>PanelCircuitLink • CircuitProtectionLink]
    ROUTING[Routing<br/>Route • Segment • Node]
    CABLE[Cable<br/>CableRun • CableCore • ConduitRun • CableInstallationSection]
    CONNECTION[Connection<br/>ElectricalConnection • ControlConnection]
    STANDARDS[Standards<br/>StandardsProfile]
    APPSVC --> PROJECT
    APPSVC --> SPATIAL
    APPSVC --> CATALOG
    APPSVC --> COMPONENT
    APPSVC --> ELECTRICAL
    APPSVC --> ROUTING
    APPSVC --> CABLE
    APPSVC --> CONNECTION
    APPSVC --> STANDARDS
    DRCE --> STANDARDS
  end

  subgraph I["Infrastructure / Adapters"]
    REPO[Repository Interfaces<br/>Project / Spatial / Catalog / Electrical / Routing / Cable / Connections / Standards]
    SKPADAPTER[SketchUp Adapter<br/>Model • AttributeDictionary • manifest/chunks]
    GEO[GeometryService / Geometry Adapter<br/>internal only, invoked inside command]
    JSON[Snapshot Storage Adapter<br/>manifest.json + domain files/chunks<br/>canonical JSON • SHA-256 • atomic write]
    FS[Filesystem / Backup / Restore]
    RES[Localization Resources<br/>locales/ru.json • uk.json • en.json]
    CATSRC[Catalog Assets / Repositories]
    APPSVC --> REPO
    REPO --> SKPADAPTER
    REPO --> JSON
    REPO --> CATSRC
    TXN --> SKPADAPTER
    APPSVC --> GEO
    GEO --> SKPADAPTER
    JSON --> FS
    SYNC --> JSON
    SYNC --> FS
    L10N --> RES
  end

  SKP[(SKP Model<br/>authoritative source of truth)]
  SNAP[(JSON Snapshot<br/>portable, versioned)]
  SKPADAPTER --> SKP
  JSON --> SNAP
```

## Правила зависимостей

- Presentation общается с Application только через Ruby Bridge (`request_id`, envelope, validation); JS никогда не изменяет SketchUp model напрямую.
- Application оркестрирует use cases, очередь мутаций, идемпотентность, одну SketchUp Operation на команду и внешнюю persistence после завершения Operation.
- Domain не зависит от SketchUp API, HtmlDialog, файловой системы, JSON/SKP-репозиториев. Каждый модуль Domain владеет только своими сущностями (Q-18); межмодульные изменения — через Application Services владельца.
- Infrastructure реализует интерфейсы репозиториев/адаптеров; GeometryService/Geometry Adapter — внутренняя проекция доменных данных и не публикует mutation endpoint для JS; внешние файловые операции выполняются только вне SketchUp Operation.
- DRC Engine и Calculations/Documentation/Export отделены от доменной модели и не мутируют проект.
- `ElectroPro_Root` (маркированная/версионированная группа), UUID-идентичность и `persistent_id` как геометрическая ссылка описаны в `geometry_spec.md`.
- Dependency rules должны проверяться архитектурными тестами/линтером в CI (Ruby не обеспечивает enforcement автоматически).
- Технические API-риски RISK-01…RISK-20 остаются **Unverified** до выполнения прототипов P-01…P-12.
