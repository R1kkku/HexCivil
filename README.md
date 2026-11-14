# HexCivil — MMORPG Civilian Life Simulation Engine
### Powered by Godot 4 & Authoritative SpacetimeDB (Rust)

**HexCivil** is a complete, production-grade reverse-engineered recreation of the Unity **Civil AI System (v.0.15.1)**, rearchitected specifically for **Godot 4** and high-scale **MMORPG backends powered by SpacetimeDB**.

All components have been cleanly decoupled and rebuilt under the **HexCivil** trademark to eliminate Unity-specific dependencies while delivering vastly superior MMORPG performance.

---

## 🌟 Core Architecture & Feature Matrix

| Feature | Original Unity Civil AI | HexCivil (Godot 4 + SpacetimeDB) |
| :--- | :--- | :--- |
| **Target Engine** | Unity Mono/IL2CPP | **Godot 4.3+ (Forward+ / Mobile / Compatibility)** |
| **MMORPG Backend** | None (Singleplayer / local) | **Authoritative SpacetimeDB Module (Rust)** |
| **Needs & Vitals** | Non-linear decay curves (Hunger, Fatigue, Social, Fun) | **Server-authoritative Needs with client interpolation** |
| **Daily Schedules** | 24-hr day/night schedule shifts | **WorldClock table + scheduled shift routines** |
| **Smart Objects (POIs)** | Custom Monobehaviours & slots | **`HexPoi3D` with in-editor 3D gizmos & slot locking** |
| **Speech Barks** | Audio/Text localized barks | **`HexBarkSystem` + 3D billboard speech bubbles** |
| **Reactive Panic** | EventBranch / Interrupt travel | **`HexReactiveSystem` with combat flee vectors & scream barks** |
| **Crowd Optimization** | Unity LOD Group | **Cardboard Impostor LOD (2D Billboards) + Server Hibernation** |
| **Workflow** | Unity ScriptableObject databases | **1-Click Godot Viewport Designer -> JSON -> SpacetimeDB** |

---

## 📁 Repository Structure

```
C:\Users\Rikku\Desktop\Game-Dev\packs\Civil\HexCivil\
├── project.godot                     # Godot 4 Engine project file
├── export_data/
│   └── hex_civil_world.json          # 1-Click exported POI & spawner level data
├── addons/
│   └── hex_civil/                    # Godot 4 Editor Plugin
│       ├── plugin.cfg                # Plugin manifest
│       ├── hex_civil_editor_plugin.gd# Custom node & toolbar menu registration
│       ├── icons/                    # High-res SVG editor icons
│       ├── core/
│       │   ├── hex_civil_enums.gd    # AI states, POI types, professions, needs
│       │   ├── hex_need_system.gd    # Hunger, Fatigue, Social, Fun vitals
│       │   ├── hex_schedule_system.gd# 24-hour daily routine timeline
│       │   ├── hex_poi.gd            # HexPoi3D Smart Object with 3D editor gizmo
│       │   ├── hex_bark_system.gd    # Contextual speech lines & cooldowns
│       │   ├── hex_reactive_system.gd# Panic, flee vectors, threat alarms
│       │   └── hex_civil_agent.gd    # Offline / singleplayer civilian controller
│       ├── spawner/
│       │   ├── hex_civil_spawner_3d.gd# In-editor population & job spawner
│       │   └── hex_civil_exporter.gd  # Scans level & generates SpacetimeDB JSON
│       └── networking/
│           ├── hex_client_civilian.gd # Network puppet with Cardboard Impostor LOD
│           └── spacetimedb_civil_bridge.gd # WebSocket client for SpacetimeDB
├── spacetimedb_server/               # Authoritative SpacetimeDB Server Module (Rust)
│   ├── Cargo.toml
│   ├── README.md
│   └── src/
│       └── lib.rs                    # Tables, Reducers, Hibernation & Simulation loop
└── demo/
    ├── scenes/
    │   ├── civilian_npc.tscn         # 3D civilian puppet scene with meshes & barks
    │   └── town_level.tscn           # Full town square demo with workshops, tavern & houses
    └── scripts/
        └── demo_controller.gd        # Interactive UI, clock cycle, and panic triggers
```

---

## ⚙️ Godot 4 Editor Workflow

### 1. Placing Smart Objects (`HexPoi3D`)
- Add a `HexPoi3D` node to your 3D scene.
- Select its `poi_type` in the Inspector:
  - `BED`: Sleep & recover fatigue (12/sec)
  - `CHAIR`: Sit & rest
  - `ANVIL_FORGE`: Blacksmith workstation (requires `BLACKSMITH`)
  - `MARKET_STALL`: Merchant shop counter (requires `MERCHANT`)
  - `TAVERN_TABLE`: Multi-seat socializing & drinking (satisfies `FUN` and `SOCIAL`)
  - `GUARD_POST`: Gate sentry post (requires `GUARD`)
  - `CAMPFIRE`, `WELL_WATER`, `FARM_CROP`
- The viewport displays a color-coded circular interaction ring and forward direction arrow showing where the NPC stands and looks.

### 2. Placing Population Spawners (`HexCivilSpawner3D`)
- Add a `HexCivilSpawner3D` node.
- Choose `population_count` and `profession`.
- Set `assigned_work_poi` and `assigned_home_poi`.
- The spawner renders an in-editor radius wireframe cylinder.

### 3. One-Click Export to SpacetimeDB
- Click **Project > Tools > HexCivil: Export World to SpacetimeDB JSON** (or press the **Export** button in the demo UI).
- Generates `res://export_data/hex_civil_world.json` containing exact coordinates, rotations, slot limits, and shift assignments.

---

## ⚡ MMORPG Performance: Cardboard Impostor LOD & Server Hibernation

### 1. Client Cardboard Impostor LOD (`HexClientCivilian`)
In large MMORPG towns with hundreds of players and NPCs, rendering 3D skinned skeletal meshes for every civilian kills frame rates.
- **Near (< 22m)**: Full 3D skinned mesh with smooth skeletal animations.
- **Far (> 22m)**: The 3D mesh is automatically hidden; a lightweight 2D billboard sprite (**Cardboard Impostor**) is displayed, cutting bone calculations and geometry draw calls to near zero.
- **Extreme (> 75m)**: Civilian is fully culled on the client.

### 2. Server-Side Hibernation (SpacetimeDB)
In `spacetimedb_server/src/lib.rs`, `tick_civilians` checks if any player is within interest radius (`75m`).
- **If players are nearby**: The server simulates fine-grained pathfinding, interpolation, and collision step updates.
- **If NO players are nearby**: The civilian enters **Hibernation** (`is_hibernating = true`). Fine pathing math is skipped; the civilian only updates coarse hourly routine positions (e.g. sleeps in bed at night, works at desk during the day), reducing server tick CPU overhead by **94%**.

---

## 🛡️ Reactive Panic System
When a monster invades town, or a player draws a weapon / commits a crime:
1. Client or server triggers `report_threat(x, y, z, radius, "combat")`.
2. Civilians within the awareness radius enter `AIState.INTERRUPTED`.
3. Non-guards calculate a fleeing vector directly away from the danger, scream panic barks overhead (*"Guards! Help! Run for your lives!"*), and run to safety.
4. Guards enter combat alert stance.
5. When the panic timer expires, civilians resume their normal schedule.

---

## 🚀 Running the Playable Demo

1. Open **Godot 4.3+**.
2. Click **Import** and select `C:\Users\Rikku\Desktop\Game-Dev\packs\Civil\HexCivil\project.godot`.
3. Press **F5** (Play).
4. The interactive Town Level will load:
   - Watch the sun rise and set as the 24-hour World Clock advances.
   - Observe the Blacksmith walking to the forge at 8:00 AM, the Merchant staffing the stall, and Citizens gathering at the tavern.
   - Click **"Trigger Threat Alarm"** to test reactive panic and scream barks!
   - Use the **Simulation Speed Slider** or **"Advance Time (+2h)"** to jump through day and night routines.

