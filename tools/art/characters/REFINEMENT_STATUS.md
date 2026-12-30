# Heroine refinement: finished 30 Dec 2026

Brief: `temp/prompt/prompt.txt` and the design sheet beside it. **Never delete `temp/prompt`.**

Both costumes are in the game and in the build in `builds/windows`: Wave Guardian (`hero_female`) and Riptide
(`hero_female_tide`, open waist). Previews, before and after: `Project_Docs/character-design-reference/heroine_previews/`.
Originals: `backup_before_refinement/`.

## The owner's wishes, all applied
Soft, rounded nose. Hourglass figure. Fuller arms, hands, shoulders and back, not muscular. Close-fitting bracers.
Full, round, lifted chest with smooth cloth over it and a wider rib cage. No bare skin of the chest: neckline and armholes
are high and the cut-out starts below the ribs. Two costumes, waist covered and waist open.
After the playtest of 30 Dec 2026: smaller gap in the middle of the chest, bridged by the cloth (`BUST`, `bust_cloth()`);
hips and seat rounder and fuller against slimmer upper thighs (`FIGURE`, `SEAT`, `shape_seat()`).

## Where to change things
- Figure and chest: tables `FIGURE` and `BUST` in `heroine.py`; neckline and armholes: `field()`; other proportions: `specs.py`.
- Movement of soft tissue, strands, breathing: `game/resources/characters/soft_motion.tres`.
- Rebuild from `tools/art/characters`: body (`build_body.py`, only after changing `specs.py`), `bash work/all.sh nobody`,
  `bash work/look.sh`, `bash work/export.sh`, then `python tools/checks.py bodies` and `python tools/gd.py export`.
- Judge her in the dressed views only. Look at side views with raised arms (surfing) after changing the neckline.

## His second costume, Stormbreaker (`hero_male_storm`)
Black and crimson, a manta wing on the shoulder, a split cape, segmented armour, glowing chest lines. Everything is in
`storm.py`; cloth movement in `game/resources/characters/cape_motion.tres`. Build it like the others with the name
`hero_male_storm`: `build_hero.py`, `work/ao.sh`, `work/tex.sh`, `export_assets.py`, `assemble.gd`, `write_scenes.py`.
