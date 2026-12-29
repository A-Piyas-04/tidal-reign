# 07 — Production Roadmap

## Production rule

Do not build the entire game in one AI-generated pass. Work in small, reviewable, runnable milestones. Every milestone must have a clear acceptance test.

## Phase 0 — Project setup and visual target

Deliverables:
- Godot project pinned to an exact version.
- Git repository.
- Folder and naming conventions.
- Input Map.
- Basic boot scene.
- Test environment.
- One visual target scene.
- Asset and license register.

Exit criteria:
- Project opens and runs cleanly.
- Windows test build launches.
- No unresolved critical import errors.

## Phase 1 — Movement vertical slice

Implement:
- Third-person camera.
- Ground movement.
- Jumping and falling.
- Water detection.
- Underwater swimming.
- Underwater sprint and stamina.
- Surface movement/surf.
- Water launch and landing.
- Water entry/exit.
- Basic movement animation blending.
- Placeholder but event-driven audio/VFX hooks.

Exit criteria:
- Traversal chain works reliably.
- Player can move between ground, surface, air, and underwater.
- No state flicker at waterline.
- Movement is enjoyable in a greybox environment.
- Performance is stable on agreed target hardware.

## Phase 2 — Water presentation

Implement:
- Ocean material and waves.
- Underwater visual treatment.
- Foam and wake.
- Bubbles.
- Splash effects.
- Water interaction visuals.
- Lighting and atmosphere test.

Exit criteria:
- Surface and underwater spaces are visually distinct.
- Water interaction is readable.
- No severe transparency or sorting artifacts.
- Performance budget is acceptable.

## Phase 3 — Combat and abilities

Implement:
- Ability framework.
- Hydro Shot.
- Tidal Blade.
- Hydro Shield.
- Additional abilities only after the first three are polished.
- Damage and health.
- Enemy hit reactions.
- Combat feedback and audio events.

Exit criteria:
- Every ability has distinct purpose.
- Hits are readable and satisfying.
- Audio and VFX are synchronized.
- No critical collision or targeting bugs.

## Phase 4 — Character presentation

Implement:
- Female protagonist model.
- Male protagonist model.
- Character selection.
- Shared gameplay controller.
- Compatible or retargeted animation setup.
- Model-specific presentation configuration.

Exit criteria:
- Both selections work through the same gameplay systems.
- Hitboxes and gameplay balance remain equivalent.
- No major animation deformation.

## Phase 5 — Enemies and boss

Implement:
- Aquatic creature AI.
- Human enemy AI.
- Mechanized enemy variant if scope permits.
- Boss phases and attacks.
- Enemy audio/VFX.
- Encounter tuning.

Exit criteria:
- Enemies are readable and fair.
- Boss is completable and tests traversal/abilities.
- AI does not become stuck in common test situations.

## Phase 6 — Level and mission production

Implement:
- Island.
- Underwater area.
- Facility.
- Ship/set-piece.
- Mission progression.
- Narrative presentation.
- Collectibles/interactions where useful.
- Checkpoints.

Exit criteria:
- Complete start-to-finish route.
- No progression blockers.
- Target playtime is approximately one hour after external playtesting.

## Phase 7 — Audio, UI, and polish

Implement:
- Final SFX.
- Ambience and music.
- Underwater mix.
- UI and menus.
- Settings.
- Controller support.
- Save/load.
- Accessibility options.
- Final VFX and animation polish.

Exit criteria:
- No placeholder audio for core actions.
- All key player actions have audio and visual feedback.
- UI is cohesive and readable.
- Saves persist correctly.

## Phase 8 — Optimization and release

Implement:
- Profiling.
- LOD and culling.
- Texture and shader optimization.
- Memory checks.
- Crash and save testing.
- Windows export.
- Clean install testing.
- Release notes and known issues.

Exit criteria:
- Meets agreed performance target.
- No critical or blocker bugs.
- Full game can be completed.
- No motion blur.
- All shipped assets have recorded licenses.

## Milestone review template

For every milestone record:
- What was implemented?
- What changed from the specification?
- What was tested?
- What failed?
- What remains broken?
- Performance observations?
- Screenshots or short capture?
- Is the milestone accepted?
- What is the next smallest task?
