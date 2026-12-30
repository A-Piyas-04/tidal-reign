"""A second opinion from an audio-language model: does each finished sound match its own description better than others?

    python listen_clap.py <out.json>
Run with temp/audio/venv (needs torch and transformers). Prints, for every event, the rank of its own description among
all descriptions, and the descriptions the model prefers.
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
os.environ.setdefault("HF_HOME", os.path.join(ROOT, "temp", "audio", "huggingface"))

import numpy as np
import torch
from transformers import ClapModel, ClapProcessor

import dsp

TEXTS = {
    "footstep_sand": "footsteps on sand", "footstep_rock": "footstep on stone", "footstep_metal": "footstep on metal grating", "footstep_wood": "footstep on wood",
    "footstep_wade": "wading through shallow water", "jump": "cloth rustle of a person jumping", "land_soft": "soft thud of feet landing", "land_hard": "heavy body thud on the ground",
    "water_enter_light": "small splash of water", "water_enter_heavy": "big splash, diving into water", "water_exit": "person coming out of water, dripping",
    "surf_start": "rushing surge of water", "surf_loop": "water spray rushing", "swim_stroke": "underwater swimming movement", "swim_fast_loop": "underwater rumble and rushing bubbles",
    "dash": "underwater whoosh", "launch": "geyser of water blasting", "player_hurt": "woman grunts when punched", "player_hurt_heavy": "woman cries out in pain",
    "player_hurt__protagonist_male": "man grunts when punched", "player_hurt_heavy__protagonist_male": "man cries out in pain", "heal": "magical shimmering chime",
    "hydro_shot_fire": "water cannon shot", "hydro_shot_impact": "water splashing against a wall", "hydro_shot_impact_armor": "metal clang with water", "blade_swing": "sword swoosh",
    "blade_hit_flesh": "wet squelchy stab", "blade_hit_armor": "sword scraping on metal", "shield_up": "water swirling", "shield_loop": "deep humming drone", "shield_block": "dull heavy impact",
    "shield_break": "glass shattering", "shield_down": "water pouring down", "vortex_cast": "whirlpool", "vortex_loop": "churning water", "vortex_end": "water collapsing splash",
    "grasp_throw": "heavy object thrown with a splash", "ability_unlock": "epic magical musical flourish", "razorfin_idle": "small creature clicking and gurgling",
    "razorfin_charge": "monster growl attack", "razorfin_bite": "jaws snapping bite", "razorfin_hurt": "creature yelp", "razorfin_death": "monster dying screech",
    "rifle_fire": "gunshot", "bullet_impact": "bullet hitting concrete", "bullet_whiz": "bullet flying past", "operative_alert": "man shouting", "operative_hurt": "man grunting in pain",
    "operative_death": "man dying groan and falling", "drone_hum_loop": "drone propeller humming", "drone_alert": "robot electronic alert", "drone_charge": "electric charging up",
    "drone_fire": "laser zap electric shot", "drone_hurt": "metal hit clank", "drone_explode": "small explosion with debris", "boss_roar": "giant monster roar", "boss_lunge": "huge monster rushing",
    "boss_bite": "giant jaws slamming shut", "boss_tail": "huge whip and water crash", "boss_orb_fire": "whale call", "boss_orb_burst": "deep underwater explosion", "boss_beam_warn": "rising scream",
    "boss_beam_loop": "deep powerful droning beam", "boss_stunned": "dazed whale moan", "boss_hurt": "whale crying in pain", "boss_pylon_break": "steel structure collapsing", "boss_phase": "furious monster scream",
    "boss_freed": "calm whale song", "beacon_loop": "low machine hum", "beacon_shutdown": "generator powering down", "door_open": "heavy metal door opening", "door_close": "heavy metal door slamming",
    "valve_turn": "squeaky rusty valve turning", "lever_pull": "heavy switch lever clunk", "pickup_health": "harp notes chime", "explosion": "large explosion", "metal_groan": "ship hull creaking",
    "alarm_loop": "alarm horn", "crystal_shatter": "crystal glass breaking", "console_beep": "computer beep", "pump_loop": "water pump engine running", "ui_confirm": "short harp pluck",
    "ui_low_health": "heartbeat", "amb_beach": "ocean waves on a beach", "amb_open_sea": "gentle waves at sea", "amb_underwater_reef": "underwater bubbles and clicking", "amb_cave": "water dripping in a cave",
    "amb_facility": "industrial room tone hum", "amb_facility_flooded": "water dripping in a metal corridor", "amb_storm": "storm with wind and waves", "amb_abyss": "deep dark underwater rumble",
    "mus_menu": "emotional orchestral theme with choir", "mus_explore": "light adventurous harp and flute music", "mus_underwater": "calm ambient underwater music",
    "mus_combat": "intense action orchestral music with drums", "mus_facility": "dark tense suspense music", "mus_ship": "epic stormy pirate orchestral music", "mus_boss_1": "epic boss battle music with choir",
    "mus_boss_2": "epic boss battle music with choir", "mus_boss_3": "epic boss battle music with choir", "mus_ending": "uplifting orchestral ending music",
}


def main():
    torch.set_num_threads(3)
    name = "laion/clap-htsat-unfused"
    model, processor = ClapModel.from_pretrained(name).eval(), ClapProcessor.from_pretrained(name)
    texts = sorted(set(TEXTS.values()))
    results = {}
    with torch.no_grad():
        words = model.get_text_features(**processor(text=texts, return_tensors="pt", padding=True))
        words = getattr(words, "pooler_output", words)
        words = torch.nn.functional.normalize(words, dim=-1)
        for event, text in TEXTS.items():
            files = sorted(p for p in glob.glob(os.path.join(dsp.OUT, "*", event + "*")) if p.endswith((".wav", ".ogg")) and os.path.splitext(os.path.basename(p))[0].rstrip("0123456789").rstrip("_") in (event, event.rstrip("0123456789").rstrip("_")))
            if not files:
                continue
            score = 0
            for path in files[:4]:
                audio = dsp.decode(path, 1, 48000)[:, 0]
                if len(audio) > 480000:
                    middle = len(audio) // 2
                    audio = audio[middle - 240000:middle + 240000]
                inputs = processor(audio=audio, sampling_rate=48000, return_tensors="pt")
                sound = model.get_audio_features(**inputs)
                sound = torch.nn.functional.normalize(getattr(sound, "pooler_output", sound), dim=-1)
                score = score + (sound @ words.T)[0].numpy()
            order = np.argsort(-score)
            rank = int(np.nonzero(order == texts.index(text))[0][0]) + 1
            results[event] = {"rank": rank, "best": [texts[i] for i in order[:3]]}
            print(f"{rank:3d}  {event:28} '{text}'  heard: {results[event]['best']}", flush=True)
    json.dump(results, open(sys.argv[1], "w"), indent=1)


if __name__ == "__main__":
    main()
