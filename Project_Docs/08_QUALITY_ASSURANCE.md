# 08 — Quality Assurance and Acceptance Tests

## 1. General testing philosophy

A feature is not complete because its script compiles. It is complete when it works in the running game, behaves correctly in edge cases, feels appropriate, and does not break existing systems.

Test continuously in the actual game build.

## 2. Movement test matrix

Test:
- Starting and stopping on flat ground.
- Running up and down slopes.
- Jumping from edges.
- Landing on uneven surfaces.
- Entering water at low and high speed.
- Exiting water onto shore.
- Crossing the waterline repeatedly.
- Underwater vertical movement.
- Underwater turning and braking.
- Sprint stamina depletion and recovery.
- Dash near obstacles.
- Surface running over changing wave heights.
- Long jump and water landing.
- Transition from underwater dash to surface launch.
- Camera behaviour during all transitions.

Acceptance:
- No stuck movement states.
- No rapid state toggling.
- No unexplained velocity spikes.
- No collision tunnelling in normal play.
- No severe animation pops.
- Controls remain responsive.

## 3. Water and attack physics tests

Test:
- Projectile collision at minimum and maximum range.
- Projectile against static and moving targets.
- Projectile against different enemy sizes.
- High-speed collision.
- Projectile lifetime cleanup.
- Shield blocking.
- Vortex target filtering.
- Grasp against valid and invalid targets.
- Water effects at surface and underwater.
- Enemy impulse limits.
- Boss reaction stability.

Acceptance:
- Hits are reliable and repeatable.
- Visual impact aligns with gameplay collision.
- No projectile passes through ordinary targets.
- Physical reactions remain readable and controlled.
- Effects do not obscure important gameplay.

## 4. Audio tests

For every core event:
- Correct sound triggers.
- Sound timing matches animation/impact.
- Positional sound comes from the correct location.
- Distance attenuation works.
- Underwater filter/mix works.
- Repeated actions do not sound identical every time where variation is needed.
- No clipping.
- Important cues remain audible in combat.
- Volume settings work and persist.

## 5. Visual tests

Check:
- Character materials and deformation.
- Texture resolution and mipmaps.
- Normal map orientation.
- Shadow quality and acne.
- Reflection stability.
- Water transparency and sorting.
- Foam and shoreline blending.
- Underwater fog visibility.
- Bloom strength.
- Tone mapping and colour grading.
- UI readability.
- Particle overdraw.
- LOD transitions.
- No motion blur in any scene or preset.

## 6. Character selection tests

- Female presentation can be selected.
- Male presentation can be selected.
- Both use shared stats and abilities.
- Both can complete the same movement and combat tests.
- Animation compatibility is correct.
- Save/load preserves selection.
- No character-specific collision imbalance.

## 7. Save/load tests

- New game.
- Save at checkpoint.
- Quit and relaunch.
- Load save.
- Invalid or missing save.
- Corrupted save fallback.
- Settings persistence.
- Versioned save migration if required.

## 8. Performance tests

Measure on agreed minimum and recommended hardware:
- Average FPS.
- 1% low FPS where tooling permits.
- Frame-time spikes.
- GPU time.
- CPU time.
- Memory usage.
- Loading time.
- Shader compilation stutter.
- Particle-heavy combat.
- Underwater scenes.
- Boss encounter.

Do not claim a performance target until tested on actual hardware.

## 9. Playtesting

Use external testers who have not watched development.

Observe:
- Can they understand movement without explanation?
- Do they discover the water traversal mechanics?
- Which actions feel best and worst?
- Are attacks readable?
- Is stamina frustrating?
- Is the camera helpful?
- Does the boss feel fair?
- Does the game feel polished?
- Where do they stop, get confused, or lose interest?

Record observations and prioritize issues by severity and frequency.
