"""Runs the pinned Godot for this project.

    python tools/gd.py import            import assets and refresh class names
    python tools/gd.py headless <args>   run without a window
    python tools/gd.py window <args>     run in a window
    python tools/gd.py export            build the Windows game into builds/windows

Overlapping imports corrupt the shared .godot cache, so an import waits for
running games and blocks new ones. This uses operating-system file locks on one
small file: each run holds one byte, an import holds all of them. The system
releases them when a process ends, however it ends, so nothing needs cleaning up.

Set GD_LIMIT to end a run after that many seconds (exit code 124). Time spent
waiting for the lock does not count.
"""

import msvcrt
import os
import re
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = r"F:\App Installers\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
SLOTS = 32
NOISE = re.compile(r"\[ *\d+% \]|DONE|^Godot Engine|^\s*$|^\x1b\[0m\s*$")


def try_lock(handle, start, count):
    handle.seek(start)
    try:
        msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, count)
        return True
    except OSError:
        return False


def release(handle, start):
    handle.seek(start)
    msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)


def play(command):
    limit = os.environ.get("GD_LIMIT")
    process = subprocess.Popen(command)
    try:
        return process.wait(float(limit) if limit else None)
    except subprocess.TimeoutExpired:
        # The console program starts the real one, so end both.
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], capture_output=True)
        return 124


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("import", "headless", "window", "export"):
        sys.exit(__doc__)
    mode, extra = sys.argv[1], sys.argv[2:]
    os.makedirs(os.path.join(ROOT, "temp"), exist_ok=True)
    path = os.path.join(ROOT, "temp", "godot.lock")
    with open(path, "a+b") as handle:
        deadline = time.time() + 900
        announced = locked = False
        while True:
            # A waiting import holds the byte after the slots, which keeps new runs from
            # starting, so that it cannot be put off for ever.
            if mode in ("import", "export"):
                announced = announced or try_lock(handle, SLOTS, 1)
                locked = announced and try_lock(handle, 0, SLOTS)
            elif try_lock(handle, SLOTS, 1):
                slot = next((slot for slot in range(SLOTS) if try_lock(handle, slot, 1)), None)
                locked = slot is not None
                # Runs beside each other keep their test saves and settings apart.
                os.environ["GAME_TEST_SLOT"] = str(slot)
                release(handle, SLOTS)
            if locked:
                break
            if time.time() > deadline:
                sys.exit("gd.py: waited 15 minutes for the Godot lock")
            time.sleep(0.1)

        command = [GODOT, "--path", os.path.join(ROOT, "game")]
        if mode == "window":
            # Stay in a window whatever the player's own settings say.
            os.environ["GAME_WINDOWED"] = "1"
            return play(command + extra)
        command.insert(1, "--headless")
        if mode == "headless":
            return play(command + extra)
        task = ["--import"]
        if mode == "export":
            os.makedirs(os.path.join(ROOT, "builds", "windows"), exist_ok=True)
            task = ["--export-release", "Windows", os.path.join(ROOT, "builds", "windows", "Tidal Reign.exe")]
        result = subprocess.run(command + task + extra, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        for line in result.stdout.decode("utf-8", "replace").splitlines():
            if not NOISE.search(line):
                print(line)
        if mode == "export" and result.returncode == 0:
            texts = os.path.join(ROOT, "builds", "windows", "LICENSES.txt")
            subprocess.run(command + ["--script", "res://editor/write_licenses.gd", "--", texts])
        return result.returncode


if __name__ == "__main__":
    sys.exit(main())
