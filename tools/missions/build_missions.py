"""Writes the mission plan of every level to game/resources/missions/.

    python tools/missions/build_missions.py          write the plans
    python tools/missions/build_missions.py --paths  list the nodes each level must have
"""

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "resources", "missions")
KINDS = ["REACH", "INTERACT", "DEFEAT", "SIGNAL", "WAIT", "TALK"]


def step(id, kind, objective="", targets=(), **more):
    return dict(id=id, kind=kind, objective=objective, targets=list(targets), **more)


ISLAND = [
    # Chapter 1: Landfall
    step("wake", "REACH", "Reach the wrecked lifeboat", ["Zones/Lifeboat"], checkpoint="beach", start_lines=["wake"],
         hint="Move with {move_forward}, look around, and jump with {jump}", music="mus_explore", ambience="amb_beach"),
    step("climb", "REACH", "Climb the shore path to the headland", ["Zones/Headland"],
         hint="Hold {sprint} to run. Run and jump to clear wider gaps"),
    step("radio", "INTERACT", "Answer the radio", ["Props/Radio"], checkpoint="headland",
         end_lines=["radio_1", "radio_2", "radio_3"]),
    step("radio_talk", "TALK", "Listen", show_marker=False),
    # Chapter 2: Open Water
    step("run_out", "SIGNAL", "Run out across the sea", ["Sea/BuoyRun"], checkpoint="shore", start_lines=["surf_hint"],
         start_calls=["Sea/BuoyRun:enable"], hint="Sprint into deep water with {sprint} and the sea will hold you up", hint_seconds=10.0),
    step("beacon_a", "INTERACT", "Shut down the first tide beacon", ["Beacons/A"], end_lines=["beacon_1"]),
    step("beacon_b", "INTERACT", "Launch up to the second beacon", ["Beacons/B"], checkpoint="stack_a",
         hint="While surfing, press {jump} on a crest to launch", end_lines=["beacon_2"]),
    step("beacon_c", "INTERACT", "Dive through the arch to the third beacon", ["Beacons/C"], checkpoint="stack_b",
         hint="Press {descend} to dive and {jump} to swim up", end_lines=["beacon_3"]),
    # Chapter 3: The Reef
    step("dive", "REACH", "Follow the song down to the reef", ["Zones/ReefEntrance"], checkpoint="stack_c",
         music="mus_underwater", ambience="amb_underwater_reef"),
    step("wreck", "REACH", "Swim through the wreck", ["Zones/WreckExit"], start_lines=["dive"],
         hint="Dodge with {dash} and a direction: forward, back or to either side. Attacks miss you meanwhile"),
    step("shrine", "INTERACT", "Touch the resonance shrine", ["Reef/Shrine"], checkpoint="reef", end_lines=["shrine"]),
    step("crystals", "SIGNAL", "Shatter the three crystals", ["Reef/Crystals/One", "Reef/Crystals/Two", "Reef/Crystals/Three"],
         start_lines=["shot_hint"], unlocks=["hydro_shot"], hint="Hold {aim} to aim and press {attack} to fire"),
    step("razorfins", "DEFEAT", "Survive the razorfins", ["Reef/Razorfins"], checkpoint="reef_fight", start_lines=["razorfins"],
         end_lines=["razorfins_done"], end_calls=["Reef/CaveGate:open"], hint="Its glow means it is about to charge. Dodge sideways with {dash}"),
    step("cave", "REACH", "Follow the cave", ["Zones/Lagoon"], music="mus_underwater", ambience="amb_cave"),
    # Chapter 4: The Outpost
    step("lagoon", "REACH", "Get onto the pier", ["Zones/Pier"], checkpoint="lagoon", start_lines=["lagoon"], music="mus_explore",
         ambience="amb_beach"),
    step("first_guards", "DEFEAT", "Take down the patrol", ["Outpost/Patrol"], start_lines=["blade_hint"], unlocks=["tidal_blade"],
         hint="Press {attack} up to three times to chain Tidal Blade", hint_seconds=9.0),
    step("yard", "DEFEAT", "Clear the yard", ["Outpost/Yard"], checkpoint="pier", start_lines=["rifles"], unlocks=["hydro_shield"],
         hint="Hold {shield} to block. Raise it just in time and it costs nothing", hint_seconds=9.0, end_lines=["outpost_clear"]),
    step("keycard", "INTERACT", "Take the keycard", ["Outpost/Keycard"], checkpoint="yard"),
    step("gate", "INTERACT", "Open the sea gate", ["Outpost/GateConsole"], end_calls=["Outpost/SeaGate:open"]),
    step("intake", "REACH", "Dive into the intake tunnel", ["Zones/Intake"], next_level="facility"),
]

FACILITY = [
    # Chapter 5: Blackwater
    step("intake", "REACH", "Follow the flooded intake", ["Zones/IntakeEnd"], checkpoint="intake", start_lines=["director_1"],
         music="mus_facility", ambience="amb_facility_flooded"),
    step("sentinels", "DEFEAT", "Fight off the sentinels", ["PumpHall/Sentinels"], checkpoint="pump_hall",
         start_lines=["facility_in"], ambience="amb_facility", hint="Sentinel armour softens your shots. Close in and cut it with {attack}"),
    step("core", "INTERACT", "Touch the pump core", ["PumpHall/Core"], checkpoint="core", end_lines=["vortex_hint"]),
    step("vortex", "DEFEAT", "Turn the hall against them", ["PumpHall/Swarm"], unlocks=["vortex"],
         hint="Stand among them and raise a Vortex around you with {ability_vortex}. Press it again to burst it", hint_seconds=9.0, end_calls=["PumpHall/LabDoor:open"]),
    step("lab", "REACH", "Enter the laboratory ring", ["Zones/Lab"], music="mus_facility"),
    step("recording_1", "INTERACT", "Play the first recording", ["Lab/Recorder1"], checkpoint="lab", end_lines=["lab_1"]),
    step("recording_2", "INTERACT", "Play the second recording", ["Lab/Recorder2"], end_lines=["lab_2", "lab_3", "lab_4"]),
    step("breakers", "SIGNAL", "Pull the breakers beyond the glass", ["Lab/Breaker1", "Lab/Breaker2"], checkpoint="breakers",
         start_lines=["grasp_hint"], unlocks=["water_grasp"], start_calls=["Lab/Breaker1:enable", "Lab/Breaker2:enable"],
         hint="Hold {ability_grasp} to seize something far away. Let go to throw it", hint_seconds=9.0,
         end_calls=["Lab/ContainmentDoor:open"]),
    step("lab_fight", "DEFEAT", "Break through the guard", ["Lab/Guard"], checkpoint="lab_guard"),
    step("valve_1", "INTERACT", "Open the first containment valve", ["Containment/Valve1"], checkpoint="containment", end_lines=["valve_1"]),
    step("valve_2", "INTERACT", "Open the second containment valve", ["Containment/Valve2"], end_lines=["valve_2"]),
    step("containment_fight", "DEFEAT", "Hold the ring", ["Containment/Defenders"], checkpoint="valves"),
    step("valve_3", "INTERACT", "Open the last containment valve", ["Containment/Valve3"], end_lines=["valve_3", "flood"],
         end_calls=["Containment/EntryGate:close", "Containment/Flood:begin", "Containment/EscapeGate:open"]),
    step("escape", "REACH", "Swim out before it collapses", ["Zones/Outflow"], checkpoint="flood", music="mus_combat",
         end_lines=["facility_out"], next_level="ship"),
]

SHIP = [
    # Chapter 6: The Resolute
    step("chase", "SIGNAL", "Surf after the control ship", ["Sea/ChaseRun"], checkpoint="open_sea", start_lines=["ship_1", "ship_2"],
         start_calls=["Sea/ChaseRun:enable"], music="mus_ship", ambience="amb_storm"),
    step("board", "REACH", "Launch onto the stern", ["Ship/Zones/Stern"], hint="Launch from a crest with {jump}"),
    step("aft", "DEFEAT", "Fight across the aft deck", ["Ship/AftDeck"], checkpoint="stern", start_lines=["ship_3"],
         end_calls=["Ship/Hull:lean_more", "Ship/Hull/MidGate:open"]),
    step("mid", "DEFEAT", "Fight through the container stacks", ["Ship/MidDeck"], checkpoint="mid_deck",
         end_calls=["Ship/Hull:lean_more", "Ship/Hull/BridgeGate:open"], hint="Water Grasp works on canisters. So does shooting them"),
    step("mast", "SIGNAL", "Destroy the transmitter", ["Ship/Hull/Transmitter"], checkpoint="bridge", start_lines=["mast"],
         start_calls=["Ship/Hull/Transmitter:enable", "Ship/MastGuard:begin"], end_lines=["ship_break"], end_calls=["Ship/MastGuard:shut_down", "Ship/Hull:sink"]),
    step("dive", "REACH", "Dive. Follow the light down", ["Zones/Deep"], start_lines=["sinking"], next_level="abyss"),
]

ABYSS = [
    # Chapter 7: The Sovereign
    step("descend", "REACH", "Descend past the wreck", ["Zones/ArenaEdge"], checkpoint="descent", music="mus_underwater",
         ambience="amb_abyss", end_lines=["abyss_1", "abyss_2"]),
    step("surge", "INTERACT", "Touch the oldest shrine", ["Arena/Shrine"], checkpoint="arena"),
    step("arrival", "WAIT", "Approach the Sovereign", seconds=3.0, marker="Boss", hint_seconds=9.0,
         hint="Press {ability_surge} to send the Leviathan Surge where you aim. It passes through everything"),
    step("boss", "DEFEAT", "Break the Crown", ["Fight"], checkpoint="boss", end_lines=["freed"]),
    step("calm", "TALK", "", show_marker=False),
    step("rest", "WAIT", "", seconds=3.0, show_marker=False, next_level="ending"),
]

PLANS = {"island": ISLAND, "facility": FACILITY, "ship": SHIP, "abyss": ABYSS}
NAMES = {"start_lines", "end_lines", "unlocks"}
STRINGS = {"start_calls", "end_calls"}
NAME = {"checkpoint", "music", "ambience", "next_level", "id"}


def value(key, item):
    if key == "kind":
        return str(KINDS.index(item))
    if key == "targets":
        return "Array[NodePath]([%s])" % ", ".join('NodePath("%s")' % path for path in item)
    if key == "marker":
        return 'NodePath("%s")' % item
    if key in NAMES:
        return "Array[StringName]([%s])" % ", ".join('&"%s"' % name for name in item)
    if key in STRINGS:
        return "Array[String]([%s])" % ", ".join('"%s"' % text for text in item)
    if key in NAME:
        return '&"%s"' % item
    return json.dumps(item)


def check(level, steps):
    lines = json.load(open(os.path.join(ROOT, "game", "resources", "dialogue", "lines.json"), encoding="utf-8"))
    project = open(os.path.join(ROOT, "game", "project.godot"), encoding="utf-8").read()
    for item in steps:
        for line in item.get("start_lines", []) + item.get("end_lines", []):
            assert line in lines, f"{level}/{item['id']}: no line {line}"
        for action in re.findall(r"\{(\w+)\}", item.get("hint", "")):
            assert f"\n{action}=" in project, f"{level}/{item['id']}: no action {action}"
    ids = [item["id"] for item in steps]
    marks = [item["checkpoint"] for item in steps if "checkpoint" in item]
    assert len(set(ids)) == len(ids) and len(set(marks)) == len(marks), f"{level}: repeated id"


def write(level, steps):
    text = '[gd_resource type="Resource" script_class="MissionPlan" format=3]\n\n'
    text += '[ext_resource type="Script" path="res://scripts/missions/mission_plan.gd" id="plan"]\n'
    text += '[ext_resource type="Script" path="res://scripts/missions/mission_step.gd" id="step"]\n'
    for item in steps:
        text += f'\n[sub_resource type="Resource" id="{item["id"]}"]\nscript = ExtResource("step")\n'
        for key, entry in item.items():
            if entry not in ("", []):
                text += f"{key} = {value(key, entry)}\n"
    listed = ", ".join(f'SubResource("{item["id"]}")' for item in steps)
    text += f'\n[resource]\nscript = ExtResource("plan")\nsteps = Array[ExtResource("step")]([{listed}])\n'
    with open(os.path.join(OUT, level + ".tres"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def main():
    for level, steps in PLANS.items():
        check(level, steps)
        if "--paths" in sys.argv:
            print(f"\n{level}: checkpoints {', '.join(s['checkpoint'] for s in steps if 'checkpoint' in s)}")
            for item in steps:
                calls = item.get("start_calls", []) + item.get("end_calls", [])
                print(f"  {item['kind']:9}{item['id']:18}{', '.join(item['targets'])}{'   calls ' + ', '.join(calls) if calls else ''}")
        else:
            write(level, steps)
            print(f"{level}: {len(steps)} steps")


if __name__ == "__main__":
    main()
