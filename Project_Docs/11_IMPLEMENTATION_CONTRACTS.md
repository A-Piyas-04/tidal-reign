# 11 — Implementation Contracts

Rules shared by everyone working on the project. Read 01-10 as well; this file wins on technical detail.

## Working rules
- Never run git. The owner does all git work.
- Everything stays inside this folder. No global installs. Nothing goes to other drives.
- Run Godot only through `python tools/gd.py`. It serialises imports, which corrupt the cache when they overlap.
  - `python tools/gd.py import` after adding assets or `class_name` scripts
  - `python tools/gd.py headless <args>` / `window <args>` to run. Always pass `--quit-after` or quit in script.
  - `python tools/gd.py export` writes the finished game to `builds/windows/`, with `LICENSES.txt`. It needs the
    official export templates in `tools/export_templates/` (git-ignored) and leaves out `editor/` and `tests/`.
- Checks: `python tools/checks.py [name parts]` (movement, combat, bodies, container,
  valves, leaps, drones, boss),
  `python tools/gd.py headless res://tests/audio_checks.tscn`, and in a window with
  `--fixed-fps 60 --disable-vsync --resolution 480x270`: `res://tests/flow_checks.tscn` (every checkpoint, saving,
  dying) and `res://tests/mission_run.tscn -- --level=<id>` (plays a level to its end; `--mortal` without healing).
- Films for judging movement by eye: `res://tests/move_film.tscn` (hero) and `res://tests/foe_film.tscn` (enemies).
- Runs started by `gd.py` keep saves and settings of their own (`test<slot>_*` in the user folder), apart from the
  player's and from each other's.
- Character build data is in `tools/art/characters/work/` (git-ignored). It is needed to rebuild animations:
  `build_anims.py <work> heroes`, `export_assets.py <work> clips`, then `gd.py import`.
- Levels are built, never edited by hand: `game/editor/levels/build_<level>.gd`.
- Blender: `tools/blender/blender.exe -b --python <script>`. Build scripts live in `tools/art/`.
- Do not edit `project.godot`; report needed changes to the lead. Edit only the folders you own.
- Do not delete files you did not create. Stop only processes you started, by id.
- Requests to outside services never contain the game's name, the owner's name or any contact detail.
- Only CC0 or owner-licensed assets. Record every one in `game/assets/ASSET_REGISTER.md`
  (file, source URL, author, licence, changes). Append only your own rows.
- Typed GDScript, small focused scripts, doc comment per class. Tuning values in Resources or exports.
- No motion blur, no TAA, no temporal upscaling, no blending of previous frames. Ever.
- `Display` (autoload) owns everything the Low, Medium and High presets change. With `adaptive` on it also lowers the
  resolution in steps (`STEPS`) while the graphics card needs more than `BUSY_TIME` ms, and raises it below `IDLE_TIME`.
  Runs with `GAME_WINDOWED=1` keep the resolution fixed, unless `GAME_ADAPTIVE=1`.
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
Costumes: `costume(hero)`, `wear(hero, costume_id)`, `wear_next(hero)`, `look(profile) -> PackedScene`, signal
`costume_changed(hero)`. The choice is saved as `"costume"`; saves without it load with the first costume.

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
- `hit_stop(seconds)`, `slow_motion(seconds)`, `shake(strength)` and `vibrate(weak, strong, seconds)`; all respect Settings.
- `warm_up()` draws every effect once behind the black screen of the first level, so none stutters on first use. It finds
  new scenes by itself.

### Settings (`scripts/core/settings.gd`), SaveSystem (`scripts/save/save_system.gd`)
Difficulty is a setting (`difficulty` 0 story, 1 normal, 2 hard). `Settings.damage_taken()` scales the damage the hero
takes, and nothing else.

## Combat
- `HitInfo` (RefCounted): `damage`, `impulse: Vector3`, `position`, `normal`, `category: StringName`
  (`projectile`, `blade`, `burst`, `grasp`, `bullet`, `bite`, `shock`, `boss`), `stagger: float`, `source: Node3D`.
- Anything that can be hit is a physics body with `receive_hit(hit: HitInfo) -> bool` (true if it took effect).
- Blows go through `HitInfo.deliver()` and `Player.receive_hit()`, which call `Impact` for everything felt.
- Attackers call `player.warn(attacker, seconds)` once, about 0.45 s before a blow can land.
- `HealthComponent` node: `maximum`, `current`, signals `changed`, `damaged(hit)`, `died(hit)`.

## Character visuals
Root `CharacterVisual` (`scripts/player/character_visual.gd`), origin at the body centre (0.9 m above the feet),
facing -Z. API, called every physics tick by `CharacterPresentation`:
- `set_motion(state: MovementState.Id, velocity: Vector3, sprinting: bool, delta: float)`
- `play_action(id: StringName)` for one-shots, listed in `ACTIONS` of `animated_character_visual.gd`: `jump`, `land`,
  `flip`, `spin`, `dodge_*`, `dodge_swim_*`, `surf_cut_*`, `hydro_shot[_left|_spin]`, `blade_1..5`, `blade_swim_1..5`,
  `shield_*`, `vortex_cast`, `vortex_end`, `grasp_*`, `hit`, `interact`
- `Player.stance` (`vortex`, `vortex_end` or empty) holds a full-body pose for as long as a power lasts
- `Player` signals: `launched(from_crest)`, `crested`, `dashed(way, medium)`, `super_charging`, `super_jumped`,
  `super_breached`, `super_jump_refused(reason)`, `super_jump_offered`, `threatened(attacker, seconds)`
- `CharacterPresentation.hide_from_view(amount)`: the camera fades the body when it has no room behind it.
- `get_socket(name: StringName) -> Node3D` for `hand_l`, `hand_r`, `chest`, `head`
- `CharacterProfile.costumes` lists `CharacterCostume` resources (`id`, `display_name`, scene). A profile without any
  uses its one scene. A costume may add loose bones of its own, as the cape of `hero_male_storm` does (`storm.py`,
  `cape_motion.tres`).
- `SoftMotion` (`soft_motion.gd`, a `SkeletonModifier3D`) adds secondary motion on top of every clip: soft tissue
  springs with hard limits, loose strands kept out of neck and shoulders, breathing, and corrective shapes for bent
  joints (`joint_shapes.json`). Everything is tuned in `resources/characters/soft_motion.tres`; `amount = 0` switches
  soft tissue off. Keep it subtle: `checks.py bodies` fails if running pushes a spring near its limit.
- Rebuild the heroine: `work/all.sh`, `work/look.sh` (pictures of both costumes), `work/export.sh`, in
  `tools/art/characters/`. Figure and chest are the tables `FIGURE` and `BUST` in `heroine.py`.
- signal `event(name: StringName)` for `footstep_l`, `footstep_r`, `blade_active_start`, `blade_active_end`

## Audio event ids
Player: `footstep_sand footstep_rock footstep_metal footstep_wood footstep_wade jump land_soft land_hard
water_enter_light water_enter_heavy water_exit surf_start surf_loop swim_stroke swim_fast_loop dash launch
stamina_empty stamina_ready player_hurt player_hurt_heavy player_death heal player_hit dodge_warning dodge_perfect
super_charge super_launch super_breach`

Abilities: `hydro_shot_fire hydro_shot_impact hydro_shot_impact_armor blade_swing blade_hit_flesh
blade_hit_armor shield_up shield_loop shield_block shield_break shield_down vortex_cast vortex_loop vortex_end
grasp_cast grasp_loop grasp_throw surge_cast surge_roar surge_hit hit_light hit_heavy hit_finisher
ability_denied ability_unlock`

Enemies: `razorfin_idle razorfin_swim_loop razorfin_swish razorfin_lunge razorfin_charge razorfin_bite razorfin_hurt razorfin_death rifle_fire bullet_impact
bullet_whiz operative_alert operative_hurt operative_death drone_hum_loop drone_alert drone_charge drone_fire
drone_hurt drone_explode`

Boss: `boss_roar boss_lunge_warn boss_lunge boss_bite boss_tail_warn boss_tail boss_orb_fire boss_orb_burst
boss_beam_warn boss_beam_loop boss_stunned boss_hurt boss_pylon_break boss_phase boss_freed`

World: `beacon_loop beacon_shutdown door_open door_close valve_turn lever_pull thunder pickup_health pickup_stamina
pickup_collectible explosion metal_groan alarm_loop crystal_shatter console_beep pump_loop checkpoint`

UI: `ui_move ui_confirm ui_back ui_pause ui_objective ui_low_health`

Ambience: `amb_beach amb_open_sea amb_underwater_reef amb_cave amb_facility amb_facility_flooded amb_storm amb_abyss`

Music: `mus_menu mus_explore mus_underwater mus_combat mus_facility mus_ship mus_boss_1 mus_boss_2 mus_boss_3 mus_ending`

## Fx ids
`splash_small splash_large splash_exit bubbles_burst hydro_shot_impact blade_hit blood_free_hit shield_hit
shield_break vortex_burst launch_burst dash_burst muzzle_flash bullet_impact explosion drone_sparks
plunge surf_carve surf_land dodge_water shot_charge shield_raise shield_wave blade_finish vortex_open
crystal_shatter pylon_break unlock_burst heal_burst footstep_wet explosion_large debris_impact resonance_burst
hit_spray hit_burst dodge_streaks super_charge super_launch super_breach super_shed surge_gather surge_break`

Effects that stay, such as fires and smoke, are scenes a level places itself; they do not go through `Fx`.

## Levels
Root script `LevelRoot` (exports `level_id`, `player`, `mission`, `music`, `ambience`, `fall_limit`). Required children:
`Player` (scenes/player/player.tscn), `CameraRig` (scenes/player/third_person_camera.tscn, `target` = Player),
`GameUi` (scenes/ui/game_ui.tscn, `player` = Player), one `LevelLighting` scene, one or more `WaterRegion`,
a `MissionRunner` named `Mission`, and `Checkpoint` markers (`id`, `order`; -Z is the view direction).
Static world bodies are layer 1 and carry metadata `surface` (`sand`, `rock`, `metal`, `wood`) for footsteps.
Terrain also carries metadata `land`: there is no water beneath it for a vortex, unlike a deck or a bridge.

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
`alerted`). `barriers` are nodes switched on only during the fight. `shut_down()` ends a fight without clearing it. Operatives need a `NavigationRegion3D`.
Spawned enemies are `top_level`, so a marker's rotation only gives the first direction. A vortex holds them through
`begin_caught`, `move_caught` and `end_caught`. `AttackTurns` limits how many attack at once.
Scripts must not `preload` a scene that needs the same script again (enemy and bullet, ability and effect). Such circles
can stall background loading; keep the path and `load()` it in `_ready`.
Enemies: `scenes/enemies/{razorfin,operative,sentinel_drone}.tscn`, boss `scenes/enemies/boss/sovereign.tscn`
(`arena` = marker in the middle of the arena floor, pillars in group `boss_pillar`, radius 53 m).

### Gadgets (`scripts/gadgets/`)
`BreakableTarget`, `GraspLever`, `Gate` (open/close), `GateCourse`, `CurrentZone`, `RisingWater` (begin),
`RockingPlatform` (lean_more, sink), `Beacon`, `TurningControl`, `AbilityShrine`; `GrabbableBody`
(set `explosive` for canisters); `Pickup` scenes in `scenes/pickups/`. `RunningMachine` (`scripts/environment/`) spins and
hums, and can be stopped. A body with metadata `see_through` (bars, grilles) stops movement but not aiming.

## Enemy visuals
`EnemyVisual` (`scripts/enemies/enemy_visual.gd`) and `SovereignVisual` (`scripts/enemies/boss/sovereign_visual.gd`)
document the calls the game makes. Bodies face -Z with the origin at the body centre. The `Visual` node of each
enemy scene is replaced by the finished visual scene.
