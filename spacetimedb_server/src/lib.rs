use spacetimedb::{reducer, table, ReducerContext, Table};
use serde::{Deserialize, Serialize};

// ----------------------------------------------------------------------------
// TABLES
// ----------------------------------------------------------------------------

#[table(name = world_clock, public)]
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct WorldClock {
    #[primary_key]
    pub id: u32,
    pub current_hour: f32, // 0.0 .. 24.0
    pub day_count: u32,
    pub time_speed_multiplier: f32,
    pub last_tick_timestamp_ms: u64,
}

#[table(name = poi_entity, public)]
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PoiEntity {
    #[primary_key]
    pub id: String,
    pub name: String,
    pub poi_type: u8, // 1: Bed, 2: Chair, 3: Anvil, 4: Market, 5: Tavern, etc.
    pub pos_x: f32,
    pub pos_y: f32,
    pub pos_z: f32,
    pub rot_y: f32,
    pub max_slots: u8,
    pub claimed_count: u8,
    pub benefit_need: u8,
    pub benefit_rate: f32,
    pub interact_anim: String,
    pub required_profession: u8,
}

#[table(name = civilian_entity, public)]
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CivilianEntity {
    #[primary_key]
    pub id: String,
    pub name: String,
    pub profession: u8, // 0: Commoner, 1: Blacksmith, 2: Merchant, 3: Farmer, 4: Guard, 5: TavernKeeper
    pub state: u8,      // 0: IDLE, 1: GOING_TO_WORK, 2: WORK, 3: HOME, 4: NEED, 5: INTERRUPTED
    pub pos_x: f32,
    pub pos_y: f32,
    pub pos_z: f32,
    pub target_x: f32,
    pub target_y: f32,
    pub target_z: f32,
    pub yaw: f32,
    pub move_speed: f32,
    pub home_poi_id: String,
    pub work_poi_id: String,
    pub active_poi_id: String,
    pub current_bark: String,
    pub bark_timer: f32,
    pub panic_timer: f32,
    pub is_hibernating: bool,
}

#[table(name = civilian_needs, public)]
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CivilianNeeds {
    #[primary_key]
    pub civilian_id: String,
    pub hunger: f32,   // 0.0 .. 100.0
    pub fatigue: f32,  // 0.0 .. 100.0
    pub social: f32,   // 0.0 .. 100.0
    pub fun: f32,      // 0.0 .. 100.0
}

#[table(name = threat_event, public)]
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ThreatEvent {
    #[primary_key]
    pub id: u64,
    pub pos_x: f32,
    pub pos_y: f32,
    pub pos_z: f32,
    pub radius: f32,
    pub duration_remaining: f32,
    pub threat_type: String,
}

#[table(name = player_interest, public)]
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PlayerInterest {
    #[primary_key]
    pub player_id: String,
    pub pos_x: f32,
    pub pos_y: f32,
    pub pos_z: f32,
    pub last_seen_ms: u64,
}

// ----------------------------------------------------------------------------
// JSON IMPORT STRUCTURES (Matches HexCivilExporter format)
// ----------------------------------------------------------------------------

#[derive(Deserialize)]
struct WorldExportJson {
    world_settings: Option<WorldSettingsJson>,
    pois: Vec<PoiJson>,
    spawners: Vec<SpawnerJson>,
}

#[derive(Deserialize)]
struct WorldSettingsJson {
    default_start_hour: Option<f32>,
    day_cycle_minutes: Option<f32>,
}

#[derive(Deserialize)]
struct Vec3Json {
    x: f32,
    y: f32,
    z: f32,
}

#[derive(Deserialize)]
struct PoiJson {
    id: String,
    name: String,
    type_int: u8,
    position: Vec3Json,
    rotation_y: f32,
    max_slots: u8,
    benefit_need: u8,
    benefit_rate: f32,
    interact_animation: String,
    required_profession: u8,
}

#[derive(Deserialize)]
struct SpawnerJson {
    id: String,
    profession_int: u8,
    count: usize,
    radius: f32,
    position: Vec3Json,
    assigned_home_poi_id: String,
    assigned_work_poi_id: String,
}

// ----------------------------------------------------------------------------
// REDUCERS
// ----------------------------------------------------------------------------

#[reducer(init)]
pub fn init(_ctx: &ReducerContext) {
    if WorldClock::find_by_id(&1).is_none() {
        WorldClock::insert(WorldClock {
            id: 1,
            current_hour: 8.0, // Start at 8:00 AM
            day_count: 1,
            time_speed_multiplier: 12.0, // 24-hr day passes in 120 real minutes
            last_tick_timestamp_ms: 0,
        });
    }
}

/// Ingests scene JSON exported by Godot's HexCivilExporter
#[reducer]
pub fn import_world_json(_ctx: &ReducerContext, json_str: String) -> Result<(), String> {
    let parsed: WorldExportJson = serde_json::from_str(&json_str)
        .map_err(|e| format!("Failed to parse world JSON: {}", e))?;

    // 1. Update World Clock if settings provided
    if let Some(settings) = parsed.world_settings {
        if let Some(clock) = WorldClock::find_by_id(&1) {
            let start_h = settings.default_start_hour.unwrap_or(8.0);
            WorldClock::update_by_id(&1, WorldClock {
                current_hour: start_h,
                ..clock
            });
        }
    }

    // 2. Insert POIs
    for p in parsed.pois {
        if PoiEntity::find_by_id(&p.id).is_some() {
            PoiEntity::delete_by_id(&p.id);
        }
        PoiEntity::insert(PoiEntity {
            id: p.id,
            name: p.name,
            poi_type: p.type_int,
            pos_x: p.position.x,
            pos_y: p.position.y,
            pos_z: p.position.z,
            rot_y: p.rotation_y,
            max_slots: p.max_slots,
            claimed_count: 0,
            benefit_need: p.benefit_need,
            benefit_rate: p.benefit_rate,
            interact_anim: p.interact_animation,
            required_profession: p.required_profession,
        });
    }

    // 3. Spawn Civilians from Spawners
    for spawner in parsed.spawners {
        for idx in 0..spawner.count {
            let civ_id = format!("{}_agent_{}", spawner.id, idx);
            if CivilianEntity::find_by_id(&civ_id).is_some() {
                CivilianEntity::delete_by_id(&civ_id);
            }
            if CivilianNeeds::find_by_civilian_id(&civ_id).is_some() {
                CivilianNeeds::delete_by_civilian_id(&civ_id);
            }

            // Pseudo-random offset inside radius
            let angle = (idx as f32) * 1.618 * 6.283;
            let offset_x = angle.cos() * (spawner.radius * 0.5);
            let offset_z = angle.sin() * (spawner.radius * 0.5);
            let px = spawner.position.x + offset_x;
            let py = spawner.position.y;
            let pz = spawner.position.z + offset_z;

            CivilianEntity::insert(CivilianEntity {
                id: civ_id.clone(),
                name: format!("Citizen_{}", idx),
                profession: spawner.profession_int,
                state: 0, // IDLE
                pos_x: px,
                pos_y: py,
                pos_z: pz,
                target_x: px,
                target_y: py,
                target_z: pz,
                yaw: 0.0,
                move_speed: 2.2,
                home_poi_id: spawner.assigned_home_poi_id.clone(),
                work_poi_id: spawner.assigned_work_poi_id.clone(),
                active_poi_id: String::new(),
                current_bark: String::new(),
                bark_timer: 0.0,
                panic_timer: 0.0,
                is_hibernating: false,
            });

            CivilianNeeds::insert(CivilianNeeds {
                civilian_id: civ_id,
                hunger: 80.0,
                fatigue: 90.0,
                social: 75.0,
                fun: 70.0,
            });
        }
    }

    Ok(())
}

/// Authoritative Server Tick: Simulates clock, needs, daily schedules, POI claiming, and reactive panic.
/// Features built-in server-side Hibernation when no players are nearby.
#[reducer]
pub fn tick_civilians(_ctx: &ReducerContext, delta_sec: f32) {
    // 1. Advance World Clock
    let mut current_hour = 8.0;
    if let Some(clock) = WorldClock::find_by_id(&1) {
        let hour_advance = (delta_sec / 3600.0) * clock.time_speed_multiplier;
        let mut new_hour = clock.current_hour + hour_advance;
        let mut new_day = clock.day_count;
        if new_hour >= 24.0 {
            new_hour -= 24.0;
            new_day += 1;
        }
        current_hour = new_hour;
        WorldClock::update_by_id(&1, WorldClock {
            current_hour: new_hour,
            day_count: new_day,
            ..clock
        });
    }

    // 2. Tick Active Threats
    let threats: Vec<ThreatEvent> = ThreatEvent::iter().collect();
    for t in &threats {
        let new_dur = t.duration_remaining - delta_sec;
        if new_dur <= 0.0 {
            ThreatEvent::delete_by_id(&t.id);
        } else {
            ThreatEvent::update_by_id(&t.id, ThreatEvent {
                duration_remaining: new_dur,
                ..t.clone()
            });
        }
    }

    // 3. Cache Player Positions for Hibernation Distance Check
    let players: Vec<PlayerInterest> = PlayerInterest::iter().collect();
    let hibernation_dist_sq = 75.0 * 75.0; // 75 meters radius

    // 4. Tick Each Civilian
    let civilians: Vec<CivilianEntity> = CivilianEntity::iter().collect();
    for mut civ in civilians {
        // Hibernation Check: Is any player within interest distance?
        let mut player_nearby = false;
        if players.is_empty() {
            // If no players are online/tracked, default to nearby or sleep
            player_nearby = true;
        } else {
            for pl in &players {
                let dx = civ.pos_x - pl.pos_x;
                let dz = civ.pos_z - pl.pos_z;
                if (dx * dx + dz * dz) <= hibernation_dist_sq {
                    player_nearby = true;
                    break;
                }
            }
        }

        civ.is_hibernating = !player_nearby;

        // If hibernating, perform coarse schedule calculation and skip fine path movement
        if civ.is_hibernating {
            perform_coarse_schedule(&mut civ, current_hour);
            CivilianEntity::update_by_id(&civ.id, civ);
            continue;
        }

        // --- Active / Non-Hibernating Simulation ---

        // Check Panic / Threat Interrupts
        let mut under_threat = false;
        for t in &threats {
            let dx = civ.pos_x - t.pos_x;
            let dz = civ.pos_z - t.pos_z;
            let dist_sq = dx * dx + dz * dz;
            if dist_sq <= (t.radius * t.radius) {
                under_threat = true;
                civ.state = 5; // INTERRUPTED
                civ.panic_timer = 10.0;
                civ.current_bark = "Guards! Help! Run for your lives!".to_string();
                civ.bark_timer = 3.0;

                // Flee away from threat
                let dist = dist_sq.sqrt().max(0.1);
                civ.target_x = civ.pos_x + (dx / dist) * 15.0;
                civ.target_z = civ.pos_z + (dz / dist) * 15.0;
                break;
            }
        }

        if under_threat || civ.panic_timer > 0.0 {
            civ.panic_timer = (civ.panic_timer - delta_sec).max(0.0);
            if civ.panic_timer <= 0.0 {
                civ.state = 0; // Return to IDLE
                civ.current_bark = String::new();
            }
        } else {
            // Normal Routine Evaluation
            evaluate_civilian_routine(&mut civ, current_hour, delta_sec);
        }

        // Move towards target position if moving
        let dx = civ.target_x - civ.pos_x;
        let dz = civ.target_z - civ.pos_z;
        let dist = (dx * dx + dz * dz).sqrt();

        if dist > 0.3 {
            let speed = if civ.state == 5 { 4.5 } else { civ.move_speed };
            let step = (speed * delta_sec).min(dist);
            civ.pos_x += (dx / dist) * step;
            civ.pos_z += (dz / dist) * step;
            civ.yaw = (-dx).atan2(-dz);
        }

        // Update Bark timer
        if civ.bark_timer > 0.0 {
            civ.bark_timer = (civ.bark_timer - delta_sec).max(0.0);
            if civ.bark_timer <= 0.0 {
                civ.current_bark = String::new();
            }
        }

        CivilianEntity::update_by_id(&civ.id, civ);
    }
}

/// Coarse schedule evaluation for hibernated / off-screen civilians
fn perform_coarse_schedule(civ: &mut CivilianEntity, current_hour: f32) {
    if current_hour >= 22.0 || current_hour < 6.0 {
        // Night -> snap to home
        civ.state = 3; // HOME
        if let Some(home) = PoiEntity::find_by_id(&civ.home_poi_id) {
            civ.pos_x = home.pos_x;
            civ.pos_z = home.pos_z;
            civ.target_x = home.pos_x;
            civ.target_z = home.pos_z;
        }
    } else if current_hour >= 8.0 && current_hour < 17.0 {
        // Work shift -> snap to workplace
        civ.state = 2; // WORK
        if let Some(work) = PoiEntity::find_by_id(&civ.work_poi_id) {
            civ.pos_x = work.pos_x;
            civ.pos_z = work.pos_z;
            civ.target_x = work.pos_x;
            civ.target_z = work.pos_z;
        }
    } else {
        civ.state = 0; // IDLE
    }
}

/// Detailed routine evaluation (Schedules + Needs + POI claiming)
fn evaluate_civilian_routine(civ: &mut CivilianEntity, current_hour: f32, delta_sec: f32) {
    // 1. Tick Needs
    if let Some(mut needs) = CivilianNeeds::find_by_civilian_id(&civ.id) {
        needs.hunger = (needs.hunger - 0.04 * delta_sec).max(0.0);
        needs.fatigue = (needs.fatigue - 0.025 * delta_sec).max(0.0);
        needs.social = (needs.social - 0.03 * delta_sec).max(0.0);
        needs.fun = (needs.fun - 0.02 * delta_sec).max(0.0);

        // Check Critical Needs
        if needs.fatigue < 20.0 {
            civ.state = 4; // DEALING_WITH_NEED
            if let Some(home) = PoiEntity::find_by_id(&civ.home_poi_id) {
                civ.target_x = home.pos_x;
                civ.target_z = home.pos_z;
                civ.active_poi_id = home.id;
            }
            // Recover fatigue if at POI
            let dist_to_target = ((civ.pos_x - civ.target_x).powi(2) + (civ.pos_z - civ.target_z).powi(2)).sqrt();
            if dist_to_target <= 1.5 {
                needs.fatigue = (needs.fatigue + 15.0 * delta_sec).min(100.0);
            }
            CivilianNeeds::update_by_civilian_id(&civ.id, needs);
            return;
        }

        CivilianNeeds::update_by_civilian_id(&civ.id, needs);
    }

    // 2. Schedule Phase
    if current_hour >= 22.0 || current_hour < 6.0 {
        // Sleep phase
        if civ.state != 3 {
            civ.state = 3; // HOME
            if let Some(home) = PoiEntity::find_by_id(&civ.home_poi_id) {
                civ.target_x = home.pos_x;
                civ.target_z = home.pos_z;
            }
        }
    } else if current_hour >= 8.0 && current_hour < 17.0 {
        // Work phase
        if civ.state != 2 && civ.state != 1 {
            civ.state = 1; // GOING_TO_WORK
            if let Some(work) = PoiEntity::find_by_id(&civ.work_poi_id) {
                civ.target_x = work.pos_x;
                civ.target_z = work.pos_z;
            }
        }
        let dist = ((civ.pos_x - civ.target_x).powi(2) + (civ.pos_z - civ.target_z).powi(2)).sqrt();
        if dist <= 1.5 {
            civ.state = 2; // WORK
        }
    } else {
        // Leisure / Morning wander
        if civ.state != 0 {
            civ.state = 0; // IDLE
        }
    }
}

/// Reducer: Player triggers interaction with a civilian
#[reducer]
pub fn player_interact_civilian(_ctx: &ReducerContext, civilian_id: String) {
    if let Some(mut civ) = CivilianEntity::find_by_id(&civilian_id) {
        civ.current_bark = match civ.profession {
            1 => "Need some fine forged steel, traveler?".to_string(),
            2 => "Welcome! Finest wares at fair prices!".to_string(),
            4 => "Keep your weapons sheathed in town, citizen.".to_string(),
            _ => "Good day to you, adventurer!".to_string(),
        };
        civ.bark_timer = 4.0;
        CivilianEntity::update_by_id(&civilian_id, civ);
    }
}

/// Reducer: Report combat, crime, or monster threat to cause nearby civilians to scream & flee
#[reducer]
pub fn report_threat(_ctx: &ReducerContext, pos_x: f32, pos_y: f32, pos_z: f32, radius: f32, threat_type: String) {
    let event_id = (pos_x as i64).abs() as u64 + (pos_z as i64).abs() as u64 + 1001;
    ThreatEvent::insert(ThreatEvent {
        id: event_id,
        pos_x,
        pos_y,
        pos_z,
        radius,
        duration_remaining: 10.0,
        threat_type,
    });
}

