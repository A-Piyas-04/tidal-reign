# 01 — Game Design Document (GDD)

## 1. High concept

Tidal Reign is a single-player, third-person aquatic-superpower action-adventure. The player controls an ocean-adapted human who can manipulate water, breathe underwater, move at high speed beneath the surface, surf across the ocean, run briefly on water, and launch into long aerial jumps.

The ocean is not just scenery. It is a traversal space, combat resource, exploration environment, and source of danger.

The game should feel powerful, fluid, readable, responsive, and satisfying. It should have a distinctive premium stylized 3D presentation with detailed characters and environments, high-quality water, polished animation, strong sound design, and deliberate visual effects.

## 2. Product definition

- Platform: Windows PC first.
- Genre: Third-person action-adventure.
- Player mode: Single-player.
- Engine: Godot 4.x.
- Target playtime: Approximately 60 minutes for the first complete release.
- Scope: A compact, polished experience, not an open-world game.
- Future expansion: New regions, missions, enemies, creatures, powers, and bosses should be possible without rewriting core systems.

Do not describe this as an unfinished prototype in player-facing materials once it is released. Internally, milestones may be called prototypes or vertical slices.

## 3. Design pillars

### Pillar A — Oceanic freedom
Movement across land, sea surface, air, and underwater space must feel coherent. The player should enjoy traversing even when no enemy or objective is present.

### Pillar B — Expressive hydrokinesis
Water powers should have readable anticipation, a strong release, satisfying impact, and clear gameplay purpose. Abilities should be useful, not merely decorative.

### Pillar C — Responsive physicality
Character movement, collisions, jumps, impacts, water entry, enemy reactions, and projectiles should feel consistent and believable within the game's stylized rules.

### Pillar D — Premium presentation
Characters, environments, materials, lighting, animation, UI, VFX, and sound must feel intentionally art-directed. Avoid placeholder-looking geometry and generic asset mixtures in the final release.

### Pillar E — Dense, authored experience
A small number of carefully designed areas should contain varied traversal, combat, exploration, environmental interactions, and memorable set-pieces.

## 4. Player fantasy

The player is an exceptional aquatic individual. The fantasy is not simply “shoot water”; it is to command the ocean as a movement medium and combat instrument.

Desired player emotions:
- Freedom while traversing open water.
- Power when launching across the surface.
- Speed and control underwater.
- Tension when entering dark deep-water spaces.
- Satisfaction when a water ability connects.
- Mastery when chaining traversal and combat actions.

## 5. Protagonist selection

At the start of a new game, the player may choose a female or male protagonist presentation.

Shared between choices:
- Gameplay code.
- Movement tuning and physics rules.
- Health and stamina.
- Abilities and upgrades.
- Progression and inventory.
- Story events and dialogue intent.
- Hitboxes should be equivalent or carefully normalized.

Potentially different:
- Character mesh and materials.
- Skeleton or retargeted rig.
- Animation library if skeleton compatibility requires it.
- Voice performance, if voice is included.
- Minor presentation details that do not change gameplay.

Do not duplicate the player controller or ability code for each character. Use a shared player scene/controller with a configurable character visual scene or presentation resource.

## 6. Core gameplay loop

1. Explore the island, ocean, and underwater spaces.
2. Discover routes, objects, threats, and mission objectives.
3. Use surface, aerial, and underwater traversal to reach locations.
4. Fight human, mechanized, and aquatic enemies.
5. Use hydrokinesis and environmental opportunities.
6. Unlock or acquire abilities and story information.
7. Complete encounters and progress toward the final boss.
8. Reach a conclusive ending that leaves room for future expansion.

## 7. Traversal modes

### Ground
Walk, run, accelerate, decelerate, turn, jump, fall, land, climb or mantle only where level design requires it.

### Surface
Run briefly across water, accelerate into a surf state, ride waves or a stylized wave path, jump, launch, and dive.

### Underwater
Swim in full 3D, ascend, descend, turn, accelerate, dash, brake, and interact with underwater objects. Normal swimming should be sustainable. High-speed swimming should consume stamina.

### Air
Jump, long-jump, launch from water, steer within designed limits, fall, and enter water with a readable splash and transition.

Transitions must be smooth and state-aware. Prevent animation pops, sudden velocity loss, and unintended state oscillation at the waterline.

## 8. Hydrokinesis ability direction

Potential ability set:
- Hydro Shot: fast ranged water projectile.
- Tidal Blade: close-range compressed-water melee.
- Hydro Shield: defensive barrier.
- Water Grasp: water tendrils that grab or displace suitable targets.
- Vortex: area control that pulls or disrupts enemies.
- Water Burst / Launch: traversal ability that propels the player.

The first release should prioritize a coherent subset rather than six shallow abilities. Target 4–6 abilities only if each has a distinct gameplay role, complete VFX/audio, clear feedback, and reliable testing.

Every ability specification must define:
- Input and activation rules.
- Targeting and range.
- Startup, active, and recovery phases.
- Cooldown and stamina cost.
- Damage / force / status effect.
- Collision behaviour.
- Interruptibility.
- Animation and VFX.
- Audio events.
- UI feedback.
- Edge cases and tests.

## 9. Enemies and boss

Enemy families:
- Aquatic predators and hostile marine creatures.
- Armed human marine operatives.
- Mechanized or autonomous underwater combat units.

Boss target:
- One memorable large aquatic or experimental deep-sea creature.
- Distinct phases or attack patterns.
- Clear telegraphs.
- Multiple opportunities for the player to use movement and abilities.
- Readable hit feedback and vulnerability windows.
- Avoid unavoidable damage and camera obstruction.

## 10. Progression and resources

Health and stamina are the initial core resources.

Stamina may be consumed by:
- High-speed underwater sprint.
- Underwater dash.
- Sustained surface sprint/surf.
- Defensive shield.
- High-cost control abilities.
- Certain traversal bursts.

Normal swimming and basic movement should not be unnecessarily restricted. Stamina regeneration must be predictable and clearly communicated.

Potential pickups:
- Health restoration.
- Stamina restoration.
- Ability unlocks or upgrades.
- Story collectibles.
Avoid adding a complex inventory unless the game design proves it necessary.

## 11. Accessibility and usability

- Remappable keyboard and mouse controls.
- Controller support should be planned from the start.
- Adjustable camera sensitivity.
- Separate music, SFX, and ambience volume.
- Subtitles if dialogue is used.
- Readable UI at 1080p and scalable layouts.
- Avoid relying only on colour to communicate critical states.
- Include an option to reduce camera shake.
- Motion blur is prohibited regardless of accessibility settings.

## 12. Success criteria

The game is not successful merely because all planned features exist. It succeeds when:
- Players enjoy movement without needing combat.
- Each movement mode is easy to understand and satisfying to master.
- Abilities feel distinct and responsive.
- Audio and VFX make actions understandable and rewarding.
- The world looks cohesive and intentional.
- The one-hour experience has a beginning, progression, climax, and ending.
- The game runs reliably on the agreed target hardware.
