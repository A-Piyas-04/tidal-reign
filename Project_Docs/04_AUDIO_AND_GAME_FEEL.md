# 04 — Audio and Game Feel Specification

## 1. Priority

Audio and game feel are core production requirements, not late-stage polish.

Every important player action must have intentional gameplay, animation, visual, and audio feedback. The final game must not ship with generic placeholder sounds for core actions.

## 2. Game feel principles

Apply:
- Immediate input response.
- Predictable movement and attack outcomes.
- Anticipation before powerful actions.
- Strong but readable impact.
- Follow-through and recovery.
- Organic motion arcs.
- Animation blending.
- Consistent timing.
- Clear state transitions.
- Controlled camera response.
- Appropriate hit-stop for selected major impacts.
- Avoid excessive effects that obscure gameplay.

“Juice” means coordinated audio, animation, VFX, UI, and camera details that improve perceived responsiveness. It does not mean adding random particles and shake to everything.

## 3. Required audio event coverage

### Player movement
- Footsteps by surface material.
- Start/stop/run.
- Jump takeoff.
- Air movement.
- Landing by surface/material and impact strength.
- Water entry at different speeds.
- Water exit.
- Surface running.
- Surf acceleration and sustained surf.
- Underwater swimming.
- Fast underwater swimming.
- Underwater dash.
- Collision with water/solid obstacles.

### Abilities
- Ability ready/unlock.
- Activation/charge.
- Release.
- Projectile travel.
- Impact.
- Shield activation and blocked hit.
- Vortex start, sustain, and end.
- Water grasp launch, contact, pull, and throw.
- Cooldown or unavailable feedback where appropriate.

### Combat
- Player attack swing.
- Enemy hit by attack type.
- Enemy armour/body material differences.
- Enemy stagger.
- Enemy defeat.
- Player hit.
- Player heavy hit.
- Block or shield impact.
- Boss telegraph.
- Boss attack.
- Boss armour break / vulnerability.
- Boss phase transition.
- Boss defeat.

### World
- Ocean ambience.
- Wind.
- Shoreline waves.
- Underwater ambience.
- Bubbles and distant creature calls.
- Facility machinery.
- Ship engines and alarms.
- Doors, switches, pickups, and mission interactions.

### UI
- Menu navigation.
- Selection confirmation.
- Pause/unpause.
- Ability selection.
- Pickup/unlock.
- Mission update.
- Warning and low-resource cues.

## 4. Audio implementation

Use Godot audio buses and named audio events.

Suggested buses:
- Master
- Music
- SFX
- Player
- Combat
- Environment
- UI
- Underwater

Use AudioStreamPlayer3D for positional world audio. Use AudioStreamPlayer for UI and other non-positional sounds where appropriate.

Support:
- Distance attenuation.
- Directionality.
- Surface and underwater mix differences.
- Low-pass filtering underwater.
- Reverb where appropriate.
- Randomized variants.
- Small pitch/volume variation within approved limits.
- Anti-repeat cooldowns.
- Voice limits and priorities.
- Separate user volume controls.

Avoid random pitch variation that makes the protagonist's signature abilities sound inconsistent. Signature sounds should remain recognizable.

## 5. Sound identity

Water sounds must not all be generic splashes. Distinguish:
- Light surface contact.
- Heavy landing.
- High-speed water entry.
- Pressurized projectile.
- Dense water impact.
- Water shield resonance.
- Underwater movement.
- Deep-water ambience.
- Magical or supernatural water manipulation.

Combat sounds must communicate hit strength and material. A hit against armour should not sound identical to a hit against a soft creature.

## 6. Visual and camera feedback

Pair audio with appropriate:
- Particles.
- Water deformation.
- Splash meshes.
- Wake trails.
- Impact flashes.
- Enemy hit reactions.
- Character recoil.
- UI confirmation.
- Brief camera response for major events.

Screen shake must be restrained, configurable, and never substitute for clear animation.

Hit-stop should be brief and selective. Do not freeze the game on every small hit. Ensure hit-stop does not break physics, audio, animation events, or input buffering.

## 7. Audio production workflow

For each sound event:
1. Define the gameplay event and intended player perception.
2. Create or source properly licensed audio.
3. Record the source and license in the asset register.
4. Implement a named audio event.
5. Test in isolation.
6. Test in the full mix.
7. Test at different distances and underwater.
8. Check repetition fatigue.
9. Confirm volume balance and clarity.
10. Approve before release.

Do not use copyrighted game audio ripped from other games. Use original, commissioned, or properly licensed sound assets.

## 8. Audio acceptance criteria

- Every core action has an intentional sound.
- Repeated actions have enough variation to avoid obvious machine-gun repetition.
- Important sounds remain audible in combat.
- Underwater audio is perceptibly different from surface audio.
- No clipping or painful transient peaks.
- Music does not mask critical gameplay cues.
- User can independently adjust music, SFX, and ambience.
- No core action relies on sound alone for critical information.
