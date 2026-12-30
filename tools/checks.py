"""Runs the automatic play checks, several groups at once.

    python tools/checks.py                all groups
    python tools/checks.py combat         groups whose name contains "combat"

Output of each group is kept in temp/checks/<group>.txt.
"""

import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "temp", "checks")
AT_ONCE = 5
GROUPS = {
    "movement_land": ("movement_checks", 60, "ground,jumping,slopes,names,blur,controls"),
    "movement_dodge": ("movement_checks", 60, "dodging,steps,rebinding"),
    "movement_waves": ("movement_checks", 60, "waves"),
    "movement_water": ("movement_checks", 60, "shoreline,surface,crossing"),
    "movement_dive": ("movement_checks", 60, "underwater,stamina,leaving,camera"),
    "movement_super": ("movement_checks", 60, "super"),
    "movement_fast": ("movement_checks", 60, "surfing,dashing"),
    "movement_flicker": ("movement_checks", 60, "flicker"),
    "movement_smooth": ("movement_checks", 144, "smooth"),
    "combat_ranged": ("combat_checks", 60, "shot,grasp"),
    "combat_vortex": ("combat_checks", 60, "vortex"),
    "combat_surge": ("combat_checks", 60, "surge"),
    "combat_close": ("combat_checks", 60, "blade,shield,player,saves"),
    "combat_feedback": ("combat_checks", 60, "feedback,signal"),
    "combat_razorfin": ("combat_checks", 60, "razorfin"),
    "combat_operative": ("combat_checks", 60, "operative"),
    "combat_drone": ("combat_checks", 60, "drone"),
    "bodies_female": ("body_checks", 60, "female"),
    "bodies_male": ("body_checks", 60, "male"),
    "container": ("container_checks", 60, ""),
    "valves": ("valve_checks", 60, ""),
    "leaps_ship": ("leap_checks", 60, "ship"),
    "leaps_island": ("leap_checks", 60, "island"),
    "drones_aft": ("drone_checks", 60, "aft"),
    "drones_mid": ("drone_checks", 60, "mid"),
    "drones_mast": ("drone_checks", 60, "mast"),
    "boss_1": ("boss_checks", 60, "phase1"),
    "boss_2": ("boss_checks", 60, "phase2"),
    "boss_3": ("boss_checks", 60, "phase3"),
    "boss_openings": ("boss_checks", 60, "spawn,pillar,cable"),
    "boss_signal": ("boss_checks", 60, "signal"),
    "boss_finish": ("boss_checks", 60, "finish"),
}


def run(name):
    scene, fps, only = GROUPS[name]
    command = [sys.executable, os.path.join(ROOT, "tools", "gd.py"), "headless", "--fixed-fps", str(fps),
               # A check whose script cannot load would otherwise run for ever.
               "--quit-after", "40000", f"res://tests/{scene}.tscn", "--", f"--only={only}"]
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env={**os.environ, "GD_LIMIT": "100"})
    code = "timeout" if result.returncode == 124 else result.returncode
    text = result.stdout.decode("utf-8", "replace")
    with open(os.path.join(OUT, name + ".txt"), "w", encoding="utf-8") as handle:
        handle.write(text)
    return name, code, text


def main():
    os.makedirs(OUT, exist_ok=True)
    wanted = [name for name in GROUPS if len(sys.argv) < 2 or any(part in name for part in sys.argv[1:])]
    bad = 0
    shown = set()
    with ThreadPoolExecutor(AT_ONCE) as pool:
        for name, code, text in pool.map(run, wanted):
            lines = text.splitlines()
            problems = [line for line in lines if "FAIL" in line or "ERROR" in line or "WARNING" in line or line.strip().startswith("at:")]
            passed = code == 0 and "ALL CHECKS PASSED" in text and not problems
            bad += not passed
            print(f"{'pass' if passed else 'LOOK'}  {name}: {sum('  ok ' in line for line in lines)} ok, exit {code}")
            fresh = [line for line in dict.fromkeys(problems) if line not in shown]
            shown.update(fresh)
            for line in fresh[:14]:
                print("      " + line.strip())
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
