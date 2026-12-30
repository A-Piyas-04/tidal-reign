# 05 — Gameplay Systems Specification

## 1. State model

Player movement states:
- Grounded.
- Ground sprint.
- Jumping.
- Falling.
- Surface traversal.
- Surface sprint/surf.
- Water launch.
- Underwater swimming.
- Underwater sprint.
- Underwater dash.
- Stunned / hit reaction.
- Ability action.
- Interaction.
- Dead / disabled.

Do not create a separate monolithic player controller for every state. Use shared input intent, state transitions, and movement profiles.

## 2. Movement model

Use a responsive custom controller based on CharacterBody3D.

Tune:
- Acceleration.
- Deceleration.
- Maximum speed.
- Turn response.
- Air control.
- Gravity.
- Jump impulse.
- Landing response.
- Ground friction.
- Underwater drag.
- Surface steering.
- Dash impulse and recovery.

Movement should be responsive but not weightless. Use acceleration curves and controlled momentum rather than instantly setting all velocity values.

### Ground
- Reliable floor detection.
- Slope handling.
- Consistent jump.
- Stable collision.
- No jitter on uneven terrain.
- Natural acceleration and braking.

### Surface
- Clear surface-running state.
- Smooth transition into surf.
- Wave-following visual and physical behaviour.
- Controlled lateral steering.
- Long jump with readable takeoff and landing.
- Avoid unwanted bouncing from wave height changes.

### Underwater
- Full 3D movement.
- Ascend and descend.
- Fast directional changes.
- Smooth acceleration.
- Drag and momentum tuned for fun.
- No requirement for oxygen in the initial design; protagonist can breathe underwater.
- Stamina limits high-speed movement, not ordinary exploration.

### Air
- Predictable trajectory.
- Limited but useful steering.
- Distinct water launch.
- Clear landing or water-entry transition.
- Avoid excessive floatiness unless deliberately tuned.

### As built
Numbers live in `movement_tuning.gd` and `resources/abilities/`.
- **Steps:** edges up to 0.36 m are climbed without jumping. Swimming against a ledge up to 3 m above the feet climbs
  out, also over rounded rocks.
- **Dodge:** four ways, from the movement keys as seen by the camera. Without a key it goes back if an enemy is close
  in front, otherwise forward. Hits miss for the first 0.28 s. Once per jump in the air; a barrel roll underwater; a
  quick side-cut that keeps the speed while surfing.
- **Surfing:** waves lift, tilt, speed up and slow the rider. Riding fast over a crest throws the rider into the air.
  A jump on the crest, or up to 0.5 s after it, leaps much higher. Surfing, launching and crest leaps cost no stamina.
- **Diving:** holding Dive in the air plunges head first. Swimming up fast leads back to surfing.
- **Super jump:** from 3 m of water. Sprint held without a direction gathers for 0.8 s and throws straight up; letting go
  early cancels it for free. While swimming fast, Jump, or heading at least 30 degrees up for 0.3 s, leaps from full speed
  in one curve, about 45 m far and 24 m high. On the way down, letting go of the direction brakes. It costs 35 stamina at
  launch and is refused under a roof or a downward current, so there is none in the facility or the Abyss.
- **Combo:** five full-body strikes with a step towards the target and a finisher that hits all around, about 0.55 s
  each. Every strike ends where the next begins. A dodge breaks off any strike.
- **Impact:** every blow, given or taken, goes through `combat/impact.gd` in three weights: spray in its direction, a body
  flash and shudder, a short stop, camera kick, controller vibration and layered sound. Stop, shake and vibration are settings.
- **Dodge signal:** each attack announces itself about 0.45 s before it lands, with a closing ring, an arrow beside the
  hero and a sound. A dodge at the last moment slows time briefly and gives stamina back.
- **Leviathan Surge:** a serpent of water rushes 70 m along the aim, through everything, for 150 damage. 28 s cooldown.
  Learned at the shrine in front of the Sovereign.
- **Hydro Shot:** alternating hands; every third shot is heavier. **Shield:** a perfect block throws attackers off.
- **Vortex:** forms around the hero and follows them for 9 s, with a radius of 11 m and a cooldown of 32 s. It drags enemies in, holds them
  helpless, hurts them in pulses and ends in a burst; pressing the key again ends it early. It needs water beneath the
  hero, at any distance. Terrain above the sea does not count, so level builders mark ground with `land` metadata. The
  boss is hurt but not moved, and any blast counts once for each enemy, however many bodies it has.

## 3. Stamina

Stamina is primarily a pacing and ability resource.

Potential costs:
- Underwater sprint: continuous.
- Dodge: discrete.
- Shield: continuous while active or per block.
- Vortex: high discrete cost.
- Super jump: high discrete cost.

Normal movement should not consume stamina. Regeneration should be predictable and visible. Avoid making the player helpless for long periods after depletion.

Tune:
- Maximum stamina.
- Consumption rates.
- Regeneration rate.
- Regeneration delay.
- Minimum activation threshold.
- Exhaustion recovery.

All values must be data-driven and playtested.

## 4. Ability framework

Create an Ability Resource/configuration system. Each ability definition should include:
- Unique ID.
- Display name and description.
- Icon.
- Input action or slot.
- Cooldown.
- Stamina cost.
- Activation requirements.
- Targeting mode.
- Range and area.
- Damage and force.
- Duration.
- Animation references.
- VFX references.
- Audio event references.
- Upgrade parameters if required.

The AbilityController should manage activation lifecycle and send events. Abilities should not directly own UI, global audio, or save systems.

## 5. Water projectile physics

Hydro Shot requirements:
- Clear launch origin.
- Configurable initial velocity.
- Gravity or trajectory behaviour as designed.
- Reliable collision detection.
- Impact position and normal.
- Target filtering.
- Damage and impulse.
- Lifetime and cleanup.
- Impact VFX and audio.
- No tunnelling at high speed.

Use ray/shape casts or continuous collision strategies for fast projectiles. Use rigid-body simulation only when its emergent behaviour improves gameplay.

## 6. Enemy reactions

Enemy reactions should use:
- Hit direction.
- Impact strength.
- Attack category.
- Enemy mass/size class.
- Armour or resistance.
- Current state and interruptibility.

Use animation for authored reactions and physical impulse for selected impacts. Do not allow arbitrary impulses to launch large enemies unrealistically or destabilize boss encounters.

## 7. Enemy AI

Start with readable finite-state machines:
- Patrol.
- Investigate.
- Detect.
- Chase.
- Attack.
- Recover.
- Search.
- Retreat or reposition.
- Stunned.
- Defeated.

Use telegraphed attacks and fair response windows. Keep AI simple enough to debug and test.

### As built
- **Facing is a promise.** An enemy attacks only where its body points, so its back is always a real opening.
- **Razorfin:** swims along its nose with a limited turn rate. It lines up, coils and glows, charges, bites with the
  jaws and peels off. A charge never arrives sooner than 0.36 s after the lunge begins, and a dodge during it always
  beats it.
- **Operative:** notices, then turns head, body and rifle in that order, aims with a visible beam and fires along the
  barrel. He looks around when idle, investigates, searches and flanks.
- **Drone:** turns to face the player before it charges a shot. It circles only where it keeps the player in view.
  When cover hides the player, it flies the shortest free way to a place that sees them and stays there for 4 s. In a
  fight its scanner finds the player again after 1.2 s, so cover buys a few seconds and never a hiding place.
- **Difficulty:** damage x0.85 on Easy and Normal, x1.0 on Hard; pauses between attacks x1.5, x1.25 and x1.0; one, two
  or three attackers at once.

## 8. Boss system

Boss should have:
- Defined phases.
- Telegraphs.
- Attack cooldowns.
- Vulnerability windows.
- Arena boundaries.
- Camera-aware attack placement.
- Clear damage feedback.
- Phase transitions.
- Recovery and defeat sequence.

Boss should challenge movement mastery, not rely on excessive health.

## 9. Interaction system

Use a shared interaction interface for:
- Doors.
- Consoles.
- Pickups.
- Mission objects.
- Environmental mechanisms.
- Traversal prompts.

Prompts should appear only when useful and should not clutter the screen.

## 10. Gameplay tuning process

Use a repeatable test arena with:
- Flat ground.
- Slopes.
- Obstacles.
- Water surface.
- Shallow and deep water.
- Test enemy.
- Projectile targets.

Expose tuning values in the inspector or Resources. Record movement metrics and player feedback. Do not tune solely by intuition after one playthrough.
