# 11 — Implementation Contracts

Rules shared by everyone working on the project. Read 01-10 as well; this file wins on technical detail.

## Working rules
- Never run git. The owner does all git work.
- Everything stays inside this folder. No global installs. Nothing goes to other drives.
- Run Godot only through `python tools/gd.py`. It serialises imports, which corrupt the cache when they overlap.
  - `python tools/gd.py import` after adding assets or `class_name` scripts
  - `python tools/gd.py headless <args>` / `window <args>` to run. Always pass `--quit-after` or quit in script.
- Blender: `tools/blender/blender.exe -b --python <script>`. Build scripts live in `tools/art/`.
- Do not edit `project.godot`; report needed changes to the lead. Edit only the folders you own.
- Do not delete files you did not create. Stop only processes you started, by id.
- Requests to outside services never contain the game's name, the owner's name or any contact detail.
- Only CC0 or owner-licensed assets. Record every one in `game/assets/ASSET_REGISTER.md`
  (file, source URL, author, licence, changes). Append only your own rows.
- Typed GDScript, small focused scripts, doc comment per class. Tuning values in Resources or exports.
- No motion blur, no TAA, no temporal upscaling, no blending of previous frames. Ever.
- Look at what you make. Render screenshots and judge them against doc 03 before calling anything done.
- Slow commands: split independent work and run it in parallel; checks should finish in about a minute.
- Scratch output goes in `temp/` (git-ignored).

## Target
Windows, Forward+, 1920x1080, 60 fps on an RTX 3050 Laptop with 4 GB of video memory. So: 1K textures for
props, 2K for heroes and large terrain, VRAM compression with mipmaps, LODs on, MultiMesh for scatter,
under 2.5 M visible triangles, under 1500 draw calls, at most 3 shadowed local lights in view.

## Units and axes
1 unit = 1 m. Y up. Characters face -Z in Godot. Still water height is y = 0 in every level.
Player: feet at origin, capsule 1.8 m by 0.35 m radius.

## Physics layers
1 world, 2 player, 3 enemy, 4 projectile, 5 interactable, 6 trigger, 7 grabbable, 8 camera_only.

## Folders (res://)
- `assets/characters/<id>/`, `assets/creatures/<id>/`, `assets/environments/<kit>/`, `assets/props/<id>/`,
  `assets/textures/`, `assets/audio/{sfx,music,ambience,voice}/`, `assets/ui/`
- `scenes/...`, `scripts/...`, `resources/...`, `shaders/...` as in doc 02.

## Autoloads
### Game (`scripts/core/game.gd`): session state
`protagonist_id`, `profile(id) -> CharacterProfile`, `is_unlocked(ability_id)`, `unlock(ability_id)`,
`go_to_level(level_id, checkpoint_id)`, `player` (current Player or null), signals `ability_unlocked(id)`,
`objective_changed(text)`, `player_died`.

### Audio (`scripts/audio/audio_director.gd`): the only way to make sound
- `play(id: StringName, at: Variant = null)`: `at` is null (non-positional), a Vector3, or a Node3D to follow.
- `start_loop(id, owner: Node3D = null) -> int`, `stop_loop(handle, fade := 0.3)`,
  `set_loop(handle, volume_linear, pitch)`
- `music(id, fade := 2.0)`, `ambience(id, fade := 2.0)`, `set_underwater(on: bool)`
- `say(line_id)`: queues a voiced line and shows its subtitle; signals `line_started(speaker_id, text, seconds)`,
  `line_finished(line_id)`
- An unknown id warns once and does nothing. Events are `AudioEvent` resources in `resources/audio_events/`.

### Fx (`scripts/core/fx.gd`): pooled effects
- `spawn(id: StringName, at: Vector3, normal := Vector3.UP, scale := 1.0) -> Node3D`
- Scenes in `scenes/effects/<id>.tscn`. The root has `restart()` and signal `finished`. Unknown ids warn once.
- `hit_stop(seconds)` and `shake(strength)`; both respect Settings.

### Settings (`scripts/core/settings.gd`), SaveSystem (`scripts/save/save_system.gd`)

## Combat
- `HitInfo` (RefCounted): `damage`, `impulse: Vector3`, `position`, `normal`, `category: StringName`
  (`projectile`, `blade`, `burst`, `grasp`, `bullet`, `bite`, `shock`, `boss`), `stagger: float`, `source: Node3D`.
- Anything that can be hit is a physics body with `receive_hit(hit: HitInfo) -> bool` (true if it took effect).
- `HealthComponent` node: `maximum`, `current`, signals `changed`, `damaged(hit)`, `died(hit)`.

## Character visuals
Root `CharacterVisual` (`scripts/player/character_visual.gd`), origin at the body centre (0.9 m above the feet),
facing -Z. API, called every physics tick by `CharacterPresentation`:
- `set_motion(state: MovementState.Id, velocity: Vector3, sprinting: bool, delta: float)`
- `play_action(id: StringName)` for one-shots: `jump`, `land`, `hydro_shot`, `blade_1..3`, `shield_start`,
  `shield_end`, `vortex`, `grasp_start`, `grasp_throw`, `dash`, `hit`, `death`, `interact`
- `get_socket(name: StringName) -> Node3D` for `hand_l`, `hand_r`, `chest`, `head`
- signal `event(name: StringName)` for `footstep_l`, `footstep_r`, `blade_active_start`, `blade_active_end`

## Audio event ids
Player: `footstep_sand footstep_rock footstep_metal footstep_wood footstep_wade jump land_soft land_hard
water_enter_light water_enter_heavy water_exit surf_start surf_loop swim_stroke swim_fast_loop dash launch
stamina_empty stamina_ready player_hurt player_hurt_heavy player_death heal`

Abilities: `hydro_shot_fire hydro_shot_impact hydro_shot_impact_armor blade_swing blade_hit_flesh
blade_hit_armor shield_up shield_loop shield_block shield_break shield_down vortex_cast vortex_loop vortex_end
grasp_cast grasp_loop grasp_throw ability_denied ability_unlock`

Enemies: `razorfin_idle razorfin_charge razorfin_bite razorfin_hurt razorfin_death rifle_fire bullet_impact
bullet_whiz operative_alert operative_hurt operative_death drone_hum_loop drone_alert drone_charge drone_fire
drone_hurt drone_explode`

Boss: `boss_roar boss_lunge_warn boss_lunge boss_bite boss_tail_warn boss_tail boss_orb_fire boss_orb_burst
boss_beam_warn boss_beam_loop boss_stunned boss_hurt boss_pylon_break boss_phase boss_freed`

World: `beacon_loop beacon_shutdown door_open door_close valve_turn lever_pull pickup_health pickup_stamina
pickup_collectible explosion metal_groan alarm_loop crystal_shatter console_beep pump_loop checkpoint`

UI: `ui_move ui_confirm ui_back ui_pause ui_objective ui_low_health`

Ambience: `amb_beach amb_open_sea amb_underwater_reef amb_cave amb_facility amb_facility_flooded amb_storm amb_abyss`

Music: `mus_menu mus_explore mus_underwater mus_combat mus_facility mus_ship mus_boss_1 mus_boss_2 mus_boss_3 mus_ending`

## Fx ids
`splash_small splash_large splash_exit bubbles_burst hydro_shot_impact blade_hit blood_free_hit shield_hit
shield_break vortex_burst launch_burst dash_burst muzzle_flash bullet_impact explosion drone_sparks
crystal_shatter pylon_break unlock_burst heal_burst footstep_wet`

## Levels
Root script `LevelRoot` (exports `level_id`, `player`, `mission`, `music`, `ambience`, `fall_limit`). Required children:
`Player` (scenes/player/player.tscn), `CameraRig` (scenes/player/third_person_camera.tscn, `target` = Player),
`GameUi` (scenes/ui/game_ui.tscn, `player` = Player), one `LevelLighting` scene, one or more `WaterRegion`,
a `MissionRunner` named `Mission`, and `Checkpoint` markers (`id`, `order`; -Z is the view direction).
Static world bodies are layer 1 and carry metadata `surface` (`sand`, `rock`, `metal`, `wood`) for footsteps.

### Missions
`MissionRunner.plan` is `resources/missions/<level>.tres`, generated by `tools/missions/build_missions.py`. Change steps
there, never in the .tres. The node paths each plan needs are listed in doc 12.
- `kind`: REACH (`MissionZone`), INTERACT (`Interactable` or subclass), DEFEAT (`Encounter`), SIGNAL (a node with
  signal `completed`), WAIT (`seconds`), TALK (queued dialogue ends). `targets` are paths from the level root.
- On start: `start_lines`, `hint`, `unlocks`, `checkpoint`, `music`, `ambience`, `start_calls` ("Path/To/Node:method").
- On completion: `end_lines`, `end_calls`, `next_level`.
- Restarting at a checkpoint skips earlier steps but repeats their `unlocks` and `end_calls`, and calls
  `restore_completed()` on their targets. Anything a later step relies on must therefore be an end call.
- Interactables the mission needs start with `enabled = false`; the runner enables them.

### Encounters
`Encounter` with children `Wave1`, `Wave2`..., each holding `EnemySpawn` markers (`enemy`, `delay`, `patrol`,
`alerted`). `barriers` are nodes switched on only during the fight. Operatives need a `NavigationRegion3D`.
Enemies: `scenes/enemies/{razorfin,operative,sentinel_drone}.tscn`, boss `scenes/enemies/boss/sovereign.tscn`
(`arena` = marker in the middle of the arena floor, pillars in group `boss_pillar`, radius 34 m).

### Gadgets (`scripts/gadgets/`)
`BreakableTarget`, `GraspLever`, `Gate` (open/close), `GateCourse`, `CurrentZone`, `RisingWater` (begin),
`RockingPlatform` (lean_more, sink), `Beacon`, `TurningControl`, `AbilityShrine`; `GrabbableBody`
(set `explosive` for canisters); `Pickup` scenes in `scenes/pickups/`.

## Enemy visuals
`EnemyVisual` (`scripts/enemies/enemy_visual.gd`) and `SovereignVisual` (`scripts/enemies/boss/sovereign_visual.gd`)
document the calls the game makes. Bodies face -Z with the origin at the body centre. The `Visual` node of each
enemy scene is replaced by the finished visual scene.
