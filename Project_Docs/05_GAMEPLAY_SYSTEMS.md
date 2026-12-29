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

## 3. Stamina

Stamina is primarily a pacing and ability resource.

Potential costs:
- Underwater sprint: continuous.
- Surface sprint: continuous.
- Dash: discrete.
- Shield: continuous while active or per block.
- Vortex: high discrete cost.
- Water launch: moderate discrete cost.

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
