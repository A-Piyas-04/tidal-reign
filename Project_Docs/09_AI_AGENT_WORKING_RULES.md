# 09 — AI Agent Working Rules

## 1. Role

Act as a senior gameplay programmer and technical collaborator working inside an existing Godot 4 project. Follow the project's GDD, TDD, art direction, audio specification, gameplay systems, roadmap, and QA documents.

Do not independently redefine the game.

## 2. Before making changes

1. Read the relevant project documents.
2. Inspect the existing project structure and current implementation.
3. Identify the smallest task that advances the current milestone.
4. List the files likely to change.
5. Identify risks and dependencies.
6. Ask for clarification if a requirement is genuinely ambiguous or conflicts with a locked decision.

Do not regenerate or replace the whole project when a targeted change is sufficient.

## 3. Implementation rules

- Use the exact Godot version pinned by the project.
- Prefer typed GDScript.
- Use signals and Resources for decoupled systems.
- Keep scripts focused.
- Avoid giant monolithic scripts.
- Avoid duplicated player logic for female and male presentations.
- Keep tuning values configurable.
- Use Input Map actions.
- Use physics-safe update methods.
- Avoid arbitrary transform changes to physics bodies.
- Handle node references safely.
- Clean up temporary nodes and effects.
- Do not introduce dependencies without explaining why.
- Preserve existing working behaviour.

## 4. Quality rules

- Do not call a feature complete until it has been run and tested.
- Run the project after significant changes.
- Check errors and warnings.
- Test edge cases.
- Test interaction with existing systems.
- Report any test that could not be run.
- Never claim a build or feature was tested if it was not.
- Keep a known-issues list.

## 5. Visual rules

- Follow `03_VISUAL_ART_DIRECTION.md`.
- Do not use primitive placeholder-looking shapes as final character or environment assets.
- Greybox geometry is allowed only during blockout/prototyping.
- Use deliberate materials, lighting, shadows, textures, composition, and post-processing.
- Bloom must be restrained.
- Motion blur is prohibited everywhere.
- Do not add visual effects merely because they are available.

## 6. Audio rules

- Follow `04_AUDIO_AND_GAME_FEEL.md`.
- Use named audio events and reusable systems.
- Every important action must have an audio feedback plan.
- Do not leave placeholder sounds in a release candidate.
- Record asset source and license.
- Test underwater and positional audio.

## 7. Physics rules

- Prefer deterministic, tunable gameplay behaviour over expensive simulation when it produces a better player experience.
- Use CharacterBody3D for controlled player movement.
- Use RigidBody3D only when dynamic physics is useful.
- Prevent high-speed tunnelling.
- Keep boss and enemy reactions within authored limits.
- Test waterline transitions and movement state changes.

## 8. Asset and copyright rules

- Do not copy protected characters, costumes, logos, symbols, storylines, or distinctive designs from existing franchises.
- Inspiration from broad genre conventions is acceptable; create original execution.
- Do not use ripped audio, models, textures, or animations from commercial games.
- Record asset licenses and source URLs.
- Do not assume an AI-generated asset is automatically commercially safe; check tool terms and asset provenance.
- Tidal Reign is a working title and must be checked for trademark conflicts before commercial release.

## 9. Task completion report

After each task, report:
- Summary of implementation.
- Files created or changed.
- Important design/technical decisions.
- Tests performed and results.
- Known issues.
- Any deviation from project documents.
- Recommended next task.

## 10. Scope discipline

Do not add new regions, enemies, powers, inventory systems, crafting, multiplayer, or unrelated features without approval.

Prioritize the current milestone and the quality of existing systems over feature count.
