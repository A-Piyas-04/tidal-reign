# 02 — Technical Design Document (TDD)

## 1. Technology baseline

- Engine: Godot 4.x stable release, pinned to an exact version at project creation.
- Language: GDScript initially.
- Platform: Windows PC.
- Renderer: Forward+ as the initial desktop target.
- Physics: Godot 3D physics with custom CharacterBody3D movement controllers and selective RigidBody3D use for physical objects.
- 3D asset interchange: glTF 2.0 / GLB.
- Source control: Git.
- Project documentation: Markdown.
- Audio: Godot audio buses, AudioStreamPlayer, and AudioStreamPlayer3D.
- Input: Godot Input Map with keyboard/mouse and controller actions.

Verify all APIs against the exact pinned Godot version. Do not mix code copied from different major engine versions.

Official references:
- Godot renderer overview: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Godot feature list: https://docs.godotengine.org/en/stable/about/list_of_features.html
- AudioStreamPlayer3D: https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html
- Physics interpolation: https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/2d_and_3d_physics_interpolation.html
- glTF support: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/index.html

## 2. Architecture principles

- Modular scenes and scripts.
- Composition over deep inheritance.
- Signals/events for communication between independent systems.
- Resources for tunable data such as abilities, enemy definitions, audio event definitions, and character presentation configurations.
- Separate simulation from presentation.
- Avoid giant manager scripts.
- Avoid hard-coded node paths spread across unrelated scripts.
- Use typed GDScript where practical.
- Keep gameplay tuning values in exported properties or Resources.
- Document public signals, methods, and non-obvious physics assumptions.

## 3. Proposed project structure

res://
  project.godot
  scenes/
    boot/
    menus/
    player/
    enemies/
    bosses/
    levels/
    interactables/
    effects/
    ui/
  scripts/
    core/
    player/
    movement/
    water/
    abilities/
    combat/
    ai/
    audio/
    camera/
    save/
    ui/
  resources/
    abilities/
    characters/
    enemies/
    audio_events/
    tuning/
  assets/
    characters/
    environments/
    creatures/
    props/
    textures/
    materials/
    animations/
    audio/
      sfx/
      music/
      ambience/
  shaders/
    water/
    environment/
    effects/
    post_processing/
  tests/
  docs/

## 4. Player architecture

Recommended composition:
- PlayerRoot: CharacterBody3D and shared gameplay identity.
- CharacterVisual: swappable female or male visual scene.
- CharacterAnimationController: AnimationTree and animation parameters.
- PlayerInputController: translates input actions into intent.
- PlayerStateMachine: coordinates ground, surface, underwater, air, combat, hit, and disabled states.
- MovementController: selects and runs the appropriate movement behaviour.
- PlayerStats: health and stamina.
- AbilityController: activation and ability lifecycle.
- InteractionController: world interaction.
- Audio/VFX event emitters: publish gameplay events; presentation systems respond.

Do not let the visual mesh determine gameplay collision dimensions. Use consistent gameplay collision shapes and tune them independently from cosmetic proportions.

## 5. Physics architecture

Use physics callbacks for physics movement and collision-sensitive operations. Avoid changing CharacterBody3D transforms arbitrarily from render-frame callbacks.

Character movement:
- CharacterBody3D for the primary player controller.
- Explicit acceleration and deceleration.
- Separate ground, surface, underwater, and air movement profiles.
- Configurable gravity and vertical control per state.
- Slope handling and floor detection.
- Collision layers and masks documented centrally.
- Physics interpolation enabled and tested where appropriate.
- Avoid unstable combinations of animation root motion and direct velocity control.

Water interaction:
- Water volumes represented by Area3D or a dedicated water-region system.
- Water surface height queried from a shared interface.
- Initial wave surface may be a deterministic procedural function.
- Player water state must use hysteresis or robust transition rules to prevent rapid toggling near the surface.
- Underwater buoyancy and drag should be tuned forces, not a full fluid solver.
- Surface traversal should follow the designed water surface while preserving responsive player control.

Water attacks:
- Projectiles use explicit velocity, collision, lifetime, and impact rules.
- Use raycasts or shape casts for fast attacks where tunnelling is possible.
- Use RigidBody3D only when actual dynamic response is required.
- Use scripted forces/impulses for predictable stylized attacks.
- Enemy reaction should combine controlled animation with physical impulse where safe.
- Large boss reactions should be authored and constrained; do not let raw physics destabilize the encounter.

## 6. Water rendering

Use a dedicated water material/shader and reusable water scene.

Potential features:
- Multi-layer scrolling normal maps.
- Procedural or vertex-displaced waves.
- Fresnel reflection.
- Depth-based colour absorption.
- Foam masks near shore and around moving objects.
- Surface highlights and controlled specular response.
- Underwater fog and colour attenuation.
- Bubble and particle systems.
- Splash decals or mesh effects.
- Wake trails for fast movement.

Do not attempt full real-time fluid simulation for the initial game. Prioritize stable appearance, readable interaction, and performance.

Transparent water can be expensive and order-dependent. Profile overdraw, sorting, reflection techniques, and shader complexity. Prefer a controlled stylized solution over stacking many expensive effects.

## 7. Rendering and performance

Initial renderer: Forward+ for Windows desktop. Reassess only if minimum hardware testing shows a compelling reason.

Graphics vocabulary to apply deliberately:
- PBR materials.
- Albedo/base colour.
- Normal maps.
- Roughness and metallic maps.
- Ambient occlusion.
- Global illumination where affordable.
- Reflection probes.
- Screen-space reflections where useful and stable.
- Bloom/glow, restrained.
- HDR and tone mapping.
- Colour grading.
- Directional and local lighting.
- Cascaded shadows.
- Volumetric fog where useful.
- Depth fog / distance attenuation.
- LOD.
- Frustum and occlusion culling.
- GPU instancing.
- Texture compression and mipmaps.
- Shader compilation and warm-up strategy.
- Physics interpolation.

Do not enable every effect indiscriminately. Each feature must improve the final image enough to justify its GPU cost.

### Absolute visual restriction
NO MOTION BLUR anywhere:
- No camera motion blur.
- No post-process motion blur.
- No per-object motion blur.
- No motion-blur shader.
- No motion-blur option hidden in quality presets.

Communicate speed using animation, trails, particles, water deformation, sound, and camera composition instead.

## 8. Animation

- Use AnimationTree for blending and state transitions.
- Use shared animation logic for both player presentations.
- Confirm whether both character models use a compatible skeleton.
- If skeletons differ, use retargeting or separate animation libraries.
- Separate gameplay state from animation state.
- Animation must never be the sole authority for critical collision or damage timing unless explicitly designed and tested.
- Use animation events or gameplay events carefully to synchronize impact frames and audio.

## 9. Audio architecture

Use named audio events/resources, not scattered hard-coded sound paths.

Suggested buses:
- Master
- Music
- SFX
- Player
- Combat
- Environment
- UI
- Underwater

Use AudioStreamPlayer3D for spatial world sounds and AudioStreamPlayer for non-positional UI/music as appropriate.

Audio event definitions should support:
- One or more sound variants.
- Volume and pitch ranges.
- Bus assignment.
- Positional/non-positional playback.
- Cooldown or anti-repeat rules.
- Priority and voice limits.
- Surface/underwater mix variants.
- Optional reverb or low-pass processing.

## 10. Save system

Single-player local save. No Supabase or online account system is required for the initial PC release.

Save:
- Selected protagonist presentation.
- Checkpoint.
- Mission progress.
- Unlocked abilities.
- Relevant collectibles.
- Settings and control preferences.

Use versioned save data and safe write practices. Validate loaded data and provide a fallback if a save is corrupted. Do not store transient physics state unless there is a specific design need.

## 11. Input and camera

Use Input Map actions, not direct hard-coded key checks.

Initial keyboard/mouse proposal is provisional:
- WASD: movement.
- Mouse: camera.
- Space: jump / surface launch.
- Shift: sprint / fast swim.
- Ctrl: dive / descend.
- Left mouse: primary attack.
- Right mouse: secondary / aim.
- Q: defensive ability.
- E: interact.
- 1–4: ability slots.
- Esc: pause.

Camera behaviour is still to be confirmed. Implement configurable follow distance, collision avoidance, smoothing, look sensitivity, underwater orientation rules, and context-aware adjustments. No motion blur.

## 12. Build and release

- Export Windows build.
- Test clean installation and launch.
- Include required runtime dependencies.
- Keep project source separate from release exports.
- Version builds.
- Maintain a known-issues list.
- Test saves across application restarts and version changes.
