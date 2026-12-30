# TIDAL REIGN — Project Documentation Pack

**Project status:** All four levels, the boss and the ending are built and playable (December 2026)  
**Working title:** Tidal Reign (not trademark-cleared)  
**Target:** Windows PC, single-player, third-person action-adventure  
**Engine:** Godot 4.x, GDScript initially  
**Visual direction:** Premium stylized hybrid 3D  
**Initial release target:** Approximately 60 minutes of designed gameplay

## Purpose

This pack is the project's current source of truth for design intent, technical direction, art direction, audio, gameplay systems, production, and testing. Documents 01-10 are the plan. Documents 11 and 12 describe what was built, and win where they differ.

Read these documents in order:

1. `01_GAME_DESIGN_DOCUMENT.md`
2. `02_TECHNICAL_DESIGN.md`
3. `03_VISUAL_ART_DIRECTION.md`
4. `04_AUDIO_AND_GAME_FEEL.md`
5. `05_GAMEPLAY_SYSTEMS.md`
6. `06_CONTENT_AND_LEVEL_PLAN.md`
7. `07_PRODUCTION_ROADMAP.md`
8. `08_QUALITY_ASSURANCE.md`
9. `09_AI_AGENT_WORKING_RULES.md`
10. `10_STORY_AND_MISSIONS.md`
11. `11_IMPLEMENTATION_CONTRACTS.md`
12. `12_LEVEL_LAYOUTS.md`

## Locked decisions

- Windows PC is the first target platform.
- Character names must stay easy to change: each name lives only in its `CharacterProfile` resource (`game/resources/characters/`). Code, scenes and saves refer to the stable `id`, never the name.
- Godot 4.x is the selected engine.
- Use GDScript for the initial implementation unless a documented technical reason justifies C#.
- Third-person camera.
- Premium stylized hybrid 3D: detailed and believable, but not photorealistic.
- Player selects a female or male protagonist presentation.
- Both protagonist options share the same gameplay systems, stats, progression, abilities, and story.
- Water traversal, water powers, character physics, audio, visual effects, and feedback are core pillars.
- No motion blur anywhere in the game.
- The intended first complete game experience is approximately one hour.
- The project must be modular and expandable, but the first release must remain a bounded, finishable experience.

## Decisions still open

Do not silently invent final answers for these:
- Minimum and recommended PC specifications.
- Final camera behaviour and camera distance.
- Final control mapping and controller layout.
- Final character names, story, and setting names.
- Final art reference board and character costume.
- Final performance target on minimum hardware.
- Exact content count and mission duration after playtesting.
- Commercial title and trademark clearance.

Use provisional defaults only where implementation requires them, document the assumption, and ask for approval before treating it as locked.

## Important production principle

Build a compact, content-rich vertical slice. Do not expand the map or add large quantities of content while the movement, combat, presentation, and feedback foundations are still weak.
