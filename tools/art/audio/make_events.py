"""Writes one AudioEvent resource per sound id. Event volume = wanted loudness in the mix minus the loudness of the file.

    python make_events.py
"""
import glob
import json
import os

import numpy as np

import dsp

GAME = os.path.join(dsp.ROOT, "game")
FOLDER = os.path.join(GAME, "resources", "audio_events")

# id: bus, loudness in the mix, pitch variation, distance at full volume, audible distance, voices, cooldown, priority.
# A distance of 0 means the sound has no place: it belongs to the player's own ears.
EVENTS = {
    # Movement
    "footstep_sand": ("Player", -33, .06, 6, 40, 4, .08, 0), "footstep_rock": ("Player", -32, .06, 6, 40, 4, .08, 0),
    "footstep_metal": ("Player", -31, .05, 6, 45, 4, .08, 0), "footstep_wood": ("Player", -31, .06, 6, 40, 4, .08, 0),
    "footstep_wade": ("Player", -29, .06, 6, 40, 4, .08, 0),
    "jump": ("Player", -31, .05, 6, 40, 2, .1, 1), "land_soft": ("Player", -29, .05, 6, 40, 2, .1, 1), "land_hard": ("Player", -23, .04, 8, 60, 2, .1, 2),
    "water_enter_light": ("Player", -25, .06, 8, 60, 3, .1, 1), "water_enter_heavy": ("Player", -18, .03, 0, 0, 2, .2, 3),
    "water_exit": ("Player", -24, .04, 0, 0, 2, .15, 1),
    "surf_start": ("Player", -22, .03, 0, 0, 1, .3, 3), "surf_loop": ("Player", -26, 0, 0, 0, 1, 0, 5),
    "swim_stroke": ("Player", -27, .07, 6, 40, 2, .15, 0), "swim_fast_loop": ("Player", -26, 0, 0, 0, 1, 0, 5),
    "dash": ("Player", -21, .03, 0, 0, 2, .1, 4), "launch": ("Player", -18, .03, 0, 0, 1, .2, 4),
    "stamina_empty": ("Player", -27, 0, 0, 0, 1, 1.0, 4), "stamina_ready": ("Player", -30, 0, 0, 0, 1, .5, 3),
    "player_hurt": ("Player", -20, .03, 0, 0, 2, .18, 7), "player_hurt_heavy": ("Player", -18, .03, 0, 0, 1, .3, 8),
    "player_death": ("Player", -18, 0, 0, 0, 1, 1.0, 9), "heal": ("Player", -24, .01, 0, 0, 1, .3, 4),
    # Abilities: almost no pitch change, so that they stay recognisable
    "hydro_shot_fire": ("Combat", -20, .015, 9, 80, 4, .05, 5), "hydro_shot_impact": ("Combat", -21, .02, 9, 80, 5, .03, 3),
    "hydro_shot_impact_armor": ("Combat", -20, .02, 9, 80, 5, .03, 3),
    "blade_swing": ("Combat", -23, .02, 0, 0, 3, .05, 4), "blade_hit_flesh": ("Combat", -19, .03, 9, 60, 4, .04, 5),
    "blade_hit_armor": ("Combat", -19, .03, 9, 60, 4, .04, 5),
    "shield_up": ("Combat", -22, .01, 0, 0, 1, .1, 5), "shield_loop": ("Combat", -30, 0, 0, 0, 1, 0, 5),
    "shield_block": ("Combat", -18, .02, 0, 0, 3, .05, 7), "shield_break": ("Combat", -17, .01, 0, 0, 1, .3, 8),
    "shield_down": ("Combat", -26, .02, 0, 0, 1, .1, 3),
    "vortex_cast": ("Combat", -18, .01, 0, 0, 2, .2, 6), "vortex_loop": ("Combat", -22, 0, 12, 90, 2, 0, 5), "vortex_end": ("Combat", -20, .02, 12, 90, 2, .1, 4),
    "grasp_cast": ("Combat", -21, .01, 9, 70, 2, .1, 5), "grasp_loop": ("Combat", -28, 0, 9, 70, 1, 0, 5), "grasp_throw": ("Combat", -19, .015, 9, 80, 2, .1, 5),
    "hit_light": ("Combat", -25, .05, 9, 60, 4, .04, 4), "hit_heavy": ("Combat", -20, .04, 10, 80, 4, .05, 6), "hit_finisher": ("Combat", -16, .02, 14, 120, 2, .1, 8),
    "player_hit": ("Player", -17, .03, 0, 0, 2, .1, 8), "dodge_warning": ("UI", -21, 0, 0, 0, 2, .12, 8), "dodge_perfect": ("Player", -18, 0, 0, 0, 1, .3, 8),
    "super_charge": ("Player", -19, 0, 0, 0, 1, .1, 6), "super_launch": ("Player", -15, .01, 0, 0, 1, .3, 8), "super_breach": ("Player", -14, .01, 0, 0, 1, .3, 8),
    "surge_cast": ("Combat", -18, 0, 0, 0, 1, .2, 8), "surge_roar": ("Combat", -13, .01, 0, 0, 1, .3, 9), "surge_hit": ("Combat", -16, .03, 20, 160, 4, .05, 7),
    "ability_denied": ("UI", -27, 0, 0, 0, 1, .25, 4), "ability_unlock": ("UI", -19, 0, 0, 0, 1, 1.0, 9),
    # Enemies
    "razorfin_idle": ("Combat", -25, .08, 9, 60, 3, .4, 1), "razorfin_swim_loop": ("Combat", -24, .06, 6, 45, 4, 0, 2),
    "razorfin_swish": ("Combat", -25, .08, 7, 45, 3, .15, 1), "razorfin_lunge": ("Combat", -18, .04, 10, 70, 3, .1, 5), "razorfin_charge": ("Combat", -21, .05, 9, 70, 3, .1, 5),
    "razorfin_bite": ("Combat", -20, .05, 9, 60, 3, .06, 4), "razorfin_hurt": ("Combat", -22, .06, 9, 60, 3, .08, 2),
    "razorfin_death": ("Combat", -21, .05, 10, 70, 3, .08, 4),
    "rifle_fire": ("Combat", -18, .03, 14, 160, 6, .03, 4), "bullet_impact": ("Combat", -26, .08, 8, 60, 5, .03, 1), "bullet_whiz": ("Combat", -23, .07, 7, 30, 3, .06, 3),
    "operative_alert": ("Combat", -21, .04, 11, 80, 2, .4, 5), "operative_hurt": ("Combat", -23, .05, 9, 60, 3, .08, 2), "operative_death": ("Combat", -21, .04, 10, 70, 3, .08, 4),
    "drone_hum_loop": ("Combat", -31, 0, 6, 45, 4, 0, 2), "drone_alert": ("Combat", -23, .02, 11, 80, 2, .3, 5), "drone_charge": ("Combat", -22, .01, 11, 80, 3, .05, 6),
    "drone_fire": ("Combat", -19, .02, 12, 110, 4, .04, 5), "drone_hurt": ("Combat", -22, .05, 9, 60, 3, .06, 2), "drone_explode": ("Combat", -16, .03, 14, 140, 3, .06, 6),
    # Leviathan
    "boss_roar": ("Combat", -14, .02, 40, 500, 1, .5, 10), "boss_lunge_warn": ("Combat", -17, .02, 35, 400, 1, .3, 10), "boss_lunge": ("Combat", -16, .02, 35, 400, 1, .3, 9),
    "boss_bite": ("Combat", -16, .03, 30, 300, 2, .15, 9), "boss_tail_warn": ("Combat", -18, .02, 35, 400, 1, .3, 10), "boss_tail": ("Combat", -16, .02, 35, 400, 1, .3, 9),
    "boss_orb_fire": ("Combat", -19, .02, 30, 300, 4, .06, 8), "boss_orb_burst": ("Combat", -18, .04, 25, 250, 4, .05, 7),
    "boss_beam_warn": ("Combat", -16, 0, 40, 500, 1, .5, 10), "boss_beam_loop": ("Combat", -17, 0, 40, 500, 1, 0, 10),
    "boss_stunned": ("Combat", -16, .02, 40, 500, 1, .5, 9), "boss_hurt": ("Combat", -18, .04, 35, 400, 2, .25, 8),
    "boss_pylon_break": ("Combat", -14, .01, 40, 500, 1, .3, 10), "boss_phase": ("Combat", -14, 0, 50, 600, 1, 1.0, 10), "boss_freed": ("Combat", -16, 0, 50, 600, 1, 1.0, 10),
    # World
    "beacon_loop": ("World", -23, 0, 14, 130, 3, 0, 3), "beacon_shutdown": ("World", -17, 0, 18, 200, 1, .3, 8),
    "door_open": ("World", -21, .02, 10, 80, 2, .1, 4), "door_close": ("World", -21, .02, 10, 80, 2, .1, 4),
    "valve_turn": ("World", -21, .02, 9, 60, 1, .1, 5), "lever_pull": ("World", -20, .03, 9, 60, 1, .1, 5),
    "pickup_health": ("World", -23, 0, 0, 0, 1, .05, 5), "pickup_stamina": ("World", -23, 0, 0, 0, 1, .05, 5), "pickup_collectible": ("World", -21, 0, 0, 0, 1, .1, 7),
    "thunder": ("World", -20, .08, 0, 0, 2, .5, 2),
    "explosion": ("World", -14, .04, 18, 260, 4, .05, 8), "metal_groan": ("World", -24, .06, 16, 160, 2, .5, 1), "alarm_loop": ("World", -25, 0, 14, 130, 2, 0, 3),
    "crystal_shatter": ("World", -18, .02, 14, 120, 2, .08, 6), "console_beep": ("World", -28, .01, 7, 35, 2, .08, 1), "pump_loop": ("World", -25, 0, 12, 90, 3, 0, 2),
    "checkpoint": ("World", -23, 0, 0, 0, 1, .5, 6),
    # Interface
    "ui_move": ("UI", -31, .02, 0, 0, 3, .03, 5), "ui_confirm": ("UI", -26, 0, 0, 0, 2, .04, 6), "ui_back": ("UI", -27, 0, 0, 0, 2, .04, 6),
    "ui_pause": ("UI", -25, 0, 0, 0, 1, .1, 6), "ui_objective": ("UI", -23, 0, 0, 0, 1, .4, 7), "ui_low_health": ("UI", -24, 0, 0, 0, 1, .5, 7),
}
# id: bus, loudness, room echo, room size
AMBIENCE = {
    "amb_beach": ("Environment", -27, 0, .5), "amb_open_sea": ("Environment", -28, 0, .5), "amb_underwater_reef": ("Underwater", -27, 0, .5),
    "amb_cave": ("Environment", -29, .55, .8), "amb_facility": ("Environment", -29, .3, .55), "amb_facility_flooded": ("Environment", -29, .4, .6),
    "amb_storm": ("Environment", -25, 0, .5), "amb_abyss": ("Underwater", -26, .2, .9),
}
MUSIC = {"mus_menu": -18, "mus_explore": -21, "mus_underwater": -21, "mus_combat": -18.5, "mus_facility": -20, "mus_ship": -18.5, "mus_boss_1": -18,
         "mus_boss_2": -17.5, "mus_boss_3": -17, "mus_ending": -17.5}
# These carry on where they left off when the game returns to them.
RESUMES = {"mus_explore", "mus_underwater", "mus_facility", *AMBIENCE}


def write(name, streams, **values):
    lines = [f'[gd_resource type="Resource" script_class="AudioEvent" load_steps={len(streams) + 2} format=3]', "",
             '[ext_resource type="Script" path="res://scripts/audio/audio_event.gd" id="event"]']
    for i, path in enumerate(streams, 1):
        kind = "AudioStreamWAV" if path.endswith(".wav") else "AudioStreamOggVorbis"
        lines.append(f'[ext_resource type="{kind}" path="res://{path}" id="s{i}"]')
    lines += ["", "[resource]", 'script = ExtResource("event")',
              "streams = Array[AudioStream]([" + ", ".join(f'ExtResource("s{i}")' for i in range(1, len(streams) + 1)) + "])"]
    for key, value in values.items():
        shown = f'&"{value}"' if isinstance(value, str) else str(value).lower() if isinstance(value, bool) else str(value)
        lines.append(f"{key} = {shown}")
    with open(os.path.join(FOLDER, name + ".tres"), "w", newline="\n") as file:
        file.write("\n".join(lines) + "\n")


def main():
    os.makedirs(FOLDER, exist_ok=True)
    levels = json.load(open(os.path.join(dsp.HERE, "sfx_levels.json")))
    for name, files in levels.items():
        bus, wanted, pitch, unit, reach, voices, cooldown, priority = EVENTS[name.split("__")[0]]
        volume = float(np.clip(wanted - np.median(list(files.values())), -30, 6))
        values = dict(bus=bus, volume_db=round(volume, 1), pitch_variation=float(pitch), looping=name.endswith("_loop"), positional=unit > 0)
        if unit:
            values.update(unit_size=float(unit), maximum_distance=float(reach))
        write(name, ["assets/audio/sfx/" + f for f in sorted(files)], **values, maximum_voices=voices, cooldown=float(cooldown), priority=priority)
    missing = [name for name in EVENTS if name not in levels]
    for name, (bus, wanted, echo, size) in AMBIENCE.items():
        write(name, [f"assets/audio/ambience/{name}.ogg"], bus=bus, volume_db=float(wanted + 26), pitch_variation=0.0, looping=True, positional=False,
              maximum_voices=1, resumes=True, room_echo=float(echo), room_size=float(size))
    for name, wanted in MUSIC.items():
        path = os.path.join(dsp.OUT, "music", name + ".ogg")
        if not os.path.exists(path):
            missing.append(name)
            continue
        write(name, [f"assets/audio/music/{name}.ogg"], bus="Music", volume_db=round(wanted - dsp.loudness(dsp.decode(path)), 1), pitch_variation=0.0, looping=True,
              positional=False, maximum_voices=1, resumes=name in RESUMES)
    print(len(glob.glob(os.path.join(FOLDER, "*.tres"))), "events; missing:", missing)


if __name__ == "__main__":
    main()
