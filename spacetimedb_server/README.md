# HexCivil SpacetimeDB Server Module

Authoritative server-side life simulation module for MMORPG townsfolk and civilian AI.

## Features
- **Authoritative World Clock**: 24-hour daily timeline advancing across day/night cycles.
- **Vitals & Needs System**: Server tracks `hunger`, `fatigue`, `social`, `fun`. When vitals cross critical thresholds, civilians seek out appropriate POIs (beds, food stalls, tavern tables).
- **Smart POI Claiming**: Beds, anvils, market stalls, and tavern seats are claimed and released on the server.
- **Server Hibernation / Distance Culling**: When no players are within the interest radius (`hibernation_dist_sq = 75m`), civilians hibernate fine path movement and update coarse hourly routines, dramatically reducing server CPU overhead for thousands of NPCs.
- **Reactive Threat & Panic**: Reducer `report_threat` triggers immediate panic fleeing and screaming barks for nearby civilians.
- **1-Click Godot Ingestion**: Reducer `import_world_json` accepts level data exported from Godot's `HexCivilExporter`.

---

## Quickstart

### 1. Install SpacetimeDB CLI
```bash
# Windows (PowerShell)
iwr https://install.spacetimedb.com -useb | iex

# Linux / macOS
curl -sSf https://install.spacetimedb.com | sh
```

### 2. Start Local SpacetimeDB
```bash
spacetime start
```

### 3. Publish Module
Inside this directory (`spacetimedb_server/`):
```bash
spacetime publish hex_civil
```

### 4. Schedule Server Simulation Tick
To run the civilian simulation loop at 10 ticks per second (100ms):
```bash
spacetime call hex_civil tick_civilians '[0.1]' --repeat 100ms
```

### 5. Ingest Godot World Export
Export your level from Godot (via `Tools > HexCivil: Export World to SpacetimeDB JSON` or `res://export_data/hex_civil_world.json`), then call:
```bash
spacetime call hex_civil import_world_json '["<PASTE_JSON_STRING_OR_FILE_CONTENT>"]'
```

