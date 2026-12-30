# 12 — Level Layouts

What each level contains, where, and which nodes the mission plans expect. Docs 03, 06 and 10 give the look, the
aims and the story. Exact node paths: `python tools/missions/build_missions.py --paths`.

## Measured movement (design to these)
| Move | Value |
|---|---|
| Run / sprint | 5.5 / 9 m/s |
| Jump height; running / sprinting gap | 1.55 m; 4 m / 7 m, so design gaps of 2.5 m / 5 m |
| Climbable slope | 45 degrees; 55 is a wall |
| Surf speed; launch | 15 m/s; 3.5 m high and 21 m long, so ledges at 2.5 m |
| Up-dash from under water | feet reach 4.2 m, so ledges at 3 m |
| Swim / fast swim | 5 / 11.5 m/s |
| Ground dash | 4 m |
| Camera | 5.5 m behind; keep indoor corridors at least 4 m wide and 3.5 m high |

## Rules for every level
- Everything visible is a finished asset from the kits. `GreyboxBlock` must not appear in a shipped level.
- The next goal is visible from the last one, framed by light, silhouette or colour. Cyan means go and interact;
  orange-red means danger or Meridian.
- No place can trap the player. Every pool, pit and cave has a way out. Level edges use rock, storm or strong
  `CurrentZone`s before any invisible wall.
- Collision is simple: boxes, capsules, convex hulls, or a trimesh for terrain only. No gaps under 0.8 m wide
  that a player could wedge into.
- Set `visibility_range_end` on small props, use MultiMesh for scatter, and bake occluders indoors.
- Two or three collectibles per level (`island_1`...), each rewarding a detour. At least one health pickup before
  every fight and after every long one.
- Checkpoints stand on safe ground (or in calm water), face the next goal, and are never within sight of an enemy.
- Scenes are generated. Change the script `game/editor/levels/build_<level>.gd`, not the scene, then run
  `python tools/gd.py window res://editor/levels/build.tscn -- --level=<level>`. It needs a window: without one,
  scattered plants cannot be saved. The builder reports every node the mission plan needs but the level lacks.
- Bodies that people should see or reach past, such as bars, carry the metadata `see_through`.

## Island (`scenes/levels/island/island.tscn`): sunrise after a storm, chapters 1 to 4
Lighting `sunrise_clearing`, sea `swell` near the stacks. North is -Z. Footprint about 420 x 420 m.
- **Beach** (south-west, x -60..0, z 80..130): crescent of wet sand, driftwood, torn cargo, lifeboat on its side
  35 m from the wake point. Water laps in from the west.
- **Shore path**: rises from the lifeboat through boulders and three gaps (3, 4, 5 m) over tide pools to the
  **headland** at y 14 (x 20, z 60), with a wrecked radio mast and the radio. From here all three beacons, the
  outpost and the horizon are in view.
- **Shore ramp** down the north side to the sea (z 30): long, straight, wide, asking to be sprinted down.
- **Buoy run**: 6 gates of paired buoys, 14 m wide, about 28 m apart in an S-curve, ending at stack A.
- **Stack A** (x 60, z -60): beacon on a shelf 0.8 m above the water. **Stack B** (x -40, z -100): shelf 2.8 m up, with
  open water before it for the launch and a rock stair on the far side as a fallback. **Stack C** (x -110, z -40): the
  beacon stands in an open grotto reached only by diving through a sea arch 5 m wide, 4 to 9 m down.
- **Reef** (x -120..-20, z -190..-110, floor 14 to 24 m down): coral gardens, kelp forest, the broken hull of a trawler
  to swim through (entrance and exit at least 4 m wide), the shrine in a ring of old carved stones with a shaft of
  light, three crystals at 8, 14 and 20 m around it. Razorfin arena 34 m across beyond the shrine.
- **Cave**: 60 m long, 6 m wide, glowing algae, one bend, rising into the lagoon.
- **Lagoon and outpost** (x 40..120, z -190..-110): sheltered basin; steel pier with a ladderless ramp out of the water;
  yard 40 x 30 m with crates, containers, a gantry 4 m up, and a water channel cutting through it as the flanking route;
  gate console; sea gate in the cliff; intake tunnel behind it 5 m down. The island wall separates it from the open sea.

## Facility (`scenes/levels/facility/facility.tscn`): chapter 5
Lighting `interior_facility`. Fully enclosed. Clean industrial modules, water-stained, orange hazard and cyan screens.
- **Intake** (flooded, 60 m, 6 m wide, one side room with a collectible), surfacing in the
- **Pump hall**: 44 x 36 x 16 m, two storeys, walkway and bridges at 3 m reached by ramps and from the central pool
  (up-dash), giant pump core in the middle standing in a 20 m pool.
- **Laboratory ring**: curved corridor around a glass tank wall looking into dark water, with a huge shape passing
  behind it; two recorders; two breaker alcoves behind bars, each in reach of Water Grasp only from in front of its own bars; canisters.
- **Containment**: round chamber 30 m across, floor at y 0, three valves at 120 degrees, one on an upper ledge, machinery
  for cover, canisters. `RisingWater` floods it from -2 to 11 m in 22 s; the escape gate is high on the wall.
- **Outflow**: 50 m flooded tube with a helping current, light at the end.

## Ship (`scenes/levels/ship/ship.tscn`): storm at night, chapter 6
Lighting `storm_night`, sea `storm`, rain and lightning.
- **Chase**: start on a rock reef at z 352; 7 gates over 260 m of big swell between drifting containers. The ship waits
  ahead, marked by smoke and by the red signal that rises from its transmitter. Its stern has a boat ramp that reaches
  below the waves, which is also the way back for anyone who falls overboard.
- **The Resolute**: hull 92 m long, 16 m wide, main deck 6 m up, bow to the north. Aft deck z 13 to 46 (boats, winches,
  crane), container stacks on the mid deck z -9 to 13 with two routes, then the mast and the bridge. Container walls with
  sliding bars (`MidGate`, `BridgeGate`) part them. `RockingPlatform` named `Ship/Hull` carries all colliding
  parts and the navigation region; roll 2.2 degrees, plus 3 degrees of list after each deck fight. Encounter markers
  stand 0.9 m above the deck; enemies are carried by it.
- **Transmitter** on the mast platform: 60 health, armoured casing, red glow, visible from the whole ship. Two drones
  (`Ship/MastGuard`) guard it and fall when it breaks. It can be shot from the deck, but not from straight below.
- **Sinking**: once `sink` runs, fires, sparks and alarms; the player dives; a cyan light leads down to `Zones/Deep`, 34 m down
  and 38 m to the east, clear of the wreck.

## Abyss (`scenes/levels/abyss/abyss.tscn`): chapter 7
Lighting `abyss`. Darkness with bioluminescence; the arena has clear blue key light, so silhouettes always read.
- **Descent**: from y -30 past the broken bow of the Resolute, hydrothermal chimneys and huge ribs, to y -95.
- **Arena**: centre floor y -120, radius 42 m of clear floor inside a bowl of cliffs, six rock pillars (4 to 5 m thick, 24 m
  tall) on a 19 m ring in group `boss_pillar`. The Sovereign waits chained in the centre, Crown burning orange.
- `Fight` is a `BossEncounter`; `Boss` is the Sovereign (state SLEEP until the fight).

## Ending (`scenes/menus/ending.tscn`) and main menu
Calm dawn, glass sea. The hero stands on a rock beside the surfaced Sovereign. The menu uses the sunrise sea with both heroes
on a rock ledge.
