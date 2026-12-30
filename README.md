# Tidal Reign

A single-player, third-person action adventure about power over water. Surf storm waves, dive to drowned ruins,
fight Meridian Deepworks and face what they woke in the deep.

Windows PC, keyboard and mouse or gamepad.

## Play

Double-click `Play_Tidal_Reign.bat`. It starts the finished build in `builds/windows/` if there is one, and
otherwise runs the project through Godot 4.7.2.

Progress is saved at every checkpoint. Choose **Continue** in the main menu to go on.

| Action | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | WASD or arrows | Left stick |
| Look | Mouse | Right stick |
| Jump, swim up, launch off a wave | Space | A |
| Dive, swim down | Ctrl | B |
| Sprint; on water, surf | Shift | L3 |
| Dodge: forward, back or to a side | F and a direction | RB and a direction |
| Attack; hold Aim to shoot | Left mouse | RT |
| Aim | Right mouse | LT |
| Hydro Shield | Q | LB |
| Vortex around you; again to end it early | 1 | Y |
| Water Grasp | 2 | D-pad up |
| Leviathan Surge, found at the shrine before the last fight | 3 | D-pad right |
| Super jump from deep water | Hold Shift; or Shift and a direction, then Space | Hold L3; or L3 and a direction, then A |
| Interact | E | X |
| Pause | Esc | Start |

**On the water:** press Jump as a wave throws you up to leap much higher, hold Dive in the air to plunge, and swim up
fast to come out surfing. Surfing costs no stamina. The vortex needs water under you, at any depth or height, and does
not work on dry land.

**Super jump:** at least 3 m under water, hold Shift without a direction to be thrown straight up. To land somewhere,
swim fast towards it and press Space, or swim fast up towards the surface: you leave the water in one long curve, about
45 m far. Let go of the direction on the way down to drop onto a deck or a rock. It needs open sky and some stamina.

**In a fight:** a ring closes around an enemy just before its attack lands, and an arrow beside you shows where it comes
from. Dodge as the ring closes to slow time for a moment and get stamina back.

Choose **Controls** in the main or pause menu to change any key or button. If it is already in use, the two actions
swap. Difficulty is under **Settings > Gameplay**, picture
quality under **Settings > Display**: choose Low if the game does not run smoothly. **Adaptive resolution** there lowers
the resolution by itself while a scene is too heavy for the graphics card, and raises it again afterwards.

## Change costume

The heroine has two costumes: **Wave Guardian**, which covers the waist, and **Riptide**, which leaves it open. Choose
one with the costume button above her name when you pick your hero, or at any time in the pause menu. Your saved game
remembers it.

The hero has two as well: **Tide Guard**, the navy suit, and **Stormbreaker**, black and crimson with a wing-shaped
shoulder guard, a split cape and heavy armour.

## Rename a character or a costume

Open the character's file in `game/resources/characters/` and change `display_name`. The name changes everywhere:
menus, subtitles and credits. Costume names are the `display_name` of each costume in the same file. Leave every `id` as it is. No recorded voice line speaks a person's name, so nothing needs to be
recorded again.

## Work on the game

- `game/` is the Godot project, `tools/` holds the build and check scripts, `Project_Docs/` the design.
- `Project_Docs/11_IMPLEMENTATION_CONTRACTS.md` explains how the parts fit together and how to run the checks.
- `python tools/gd.py export` makes the Windows build. It needs the Godot 4.7.2 export templates in
  `tools/export_templates/`.
- `game/assets/ASSET_REGISTER.md` lists the source and licence of every asset.
