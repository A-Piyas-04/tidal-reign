"""Writes the showcase scenes for the kits: small arranged sets for screenshots.

    python make_showcase.py [name ...]

These are not levels. They show how the pieces go together.
"""
import math
import os
import random
import sys

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "game"))


class Scene:
    def __init__(self, name, lighting):
        self.name, self.links, self.subs, self.nodes, self.count = name, {}, [], [], 0
        if lighting:
            self.put(f"lighting/{lighting}", name="Lighting")

    def link(self, path, kind="PackedScene"):
        if path not in self.links:
            self.links[path] = (len(self.links) + 1, kind)
        return f'ExtResource("{self.links[path][0]}")'

    def put(self, piece, at=(0, 0, 0), yaw=0.0, scale=1.0, name=None, extra="", tilt=0.0):
        """piece is kit/name. yaw in degrees."""
        self.count += 1
        name = name or f"{piece.split('/')[-1].title().replace('_', '')}{self.count}"
        a, t = math.radians(yaw), math.radians(tilt)
        c, s, ct, st = math.cos(a), math.sin(a), math.cos(t), math.sin(t)
        rows = [(c, s * st, s * ct), (0, ct, -st), (-s, c * st, c * ct)]
        numbers = ", ".join("%.4f" % (v * scale) for row in rows for v in row) + ", " + ", ".join("%.3f" % v for v in at)
        path = piece if piece.startswith("res://") else f"res://scenes/environment/{piece}.tscn"
        self.nodes.append(f'[node name="{name}" parent="." instance={self.link(path)}]\ntransform = Transform3D({numbers})\n{extra}')

    def node(self, name, kind, body, parent="."):
        self.nodes.append(f'[node name="{name}" type="{kind}" parent="{parent}"]\n{body}\n')

    def light(self, at, color, energy, reach, shadow=False):
        self.count += 1
        self.node(f"Lamp{self.count}", "OmniLight3D", f"position = Vector3({at[0]}, {at[1]}, {at[2]})\nlight_color = Color({color[0]}, {color[1]}, {color[2]}, 1)\nlight_energy = {energy}\nomni_range = {reach}\nshadow_enabled = {str(shadow).lower()}\nlight_specular = 0.4")

    def spot(self, at, turn, color, energy, reach, angle, shadow=True):
        self.count += 1
        self.node(f"Spot{self.count}", "SpotLight3D", f"position = Vector3({at[0]}, {at[1]}, {at[2]})\nrotation_degrees = Vector3({turn[0]}, {turn[1]}, {turn[2]})\nlight_color = Color({color[0]}, {color[1]}, {color[2]}, 1)\nlight_energy = {energy}\nspot_range = {reach}\nspot_angle = {angle}\nshadow_enabled = {str(shadow).lower()}\nlight_specular = 0.4")

    def ground(self, material, body):
        script = self.link("res://scripts/environment/showcase_ground.gd", "Script")
        self.node("Ground", "MeshInstance3D", f'script = {script}\nground_material = {self.link(f"res://resources/materials/{material}.tres", "Material")}\n{body}')

    def water(self, body="size = Vector2(1000, 1000)\ndepth = 60.0"):
        self.nodes.append(f'[node name="Water" parent="." instance={self.link("res://scenes/levels/water_region.tscn")}]\n{body}\n')

    def save(self):
        parts = ["[gd_scene format=3]\n"]
        parts += [f'[ext_resource type="{kind}" path="{path}" id="{i}"]' for path, (i, kind) in self.links.items()]
        parts += [""] + self.subs + [f'[node name="{self.name.title().replace("_", "")}Showcase" type="Node3D"]\n'] + self.nodes
        with open(os.path.join(GAME, "scenes", "environment", "showcase", self.name + ".tscn"), "w", newline="\n") as handle:
            handle.write("\n".join(parts))
        print("showcase", self.name, self.count)


def facility():
    s = Scene("facility", "interior_facility")
    k = "industrial/"
    rng = random.Random(4)
    for i in range(7):
        for j in range(7):
            x, z = (i - 3) * 4, (j - 3) * 4
            edge = max(abs(i - 3), abs(j - 3))
            s.put(k + ("floor_4x4_grate" if edge == 2 else "floor_4x4"), (x, 0, z))
            if edge >= 2:
                s.put(k + ("ceiling_4x4_lit" if edge == 3 and (i + j) % 3 == 0 else "ceiling_4x4"), (x, 12, z))
    for level in range(3):
        for i in range(7):
            x = (i - 3) * 4
            back = ["wall_4x4", "wall_4x4_pipes", "wall_4x4_window", "doorway_4x4", "wall_4x4_window", "wall_4x4_pipes", "wall_4x4"][i]
            if level:
                back = ["wall_4x4", "wall_4x4_pipes", "wall_4x4", "wall_4x4", "wall_4x4", "wall_4x4_pipes", "wall_4x4"][i]
            s.put(k + back, (x, level * 4, -14.2), 180)
            for side in (-1, 1):
                kind = rng.choice(["wall_4x4", "wall_4x4", "wall_4x4_pipes", "wall_4x4_window"])
                s.put(k + kind, (side * 14.2, level * 4, x), 90 * side)
        for sx in (-1, 1):
            s.put(k + "wall_corner", (sx * 14.1, level * 4, -14.1))
    s.put(k + "door_leaf", (0, 0, -14.2), 180)
    s.put(k + "pump_core", (0, 0, 0), 25, name="Core")
    for sx in (-1, 1):
        for sz in (-1, 1):
            for level in range(3):
                s.put(k + "column_4m", (sx * 10, level * 4, sz * 10))
    # A gallery at 4 m along the back wall
    for i in range(7):
        x = (i - 3) * 4
        s.put(k + "steel_deck_4x4", (x, 4, -12))
        s.put(k + "railing_4m", (x, 4, -10.05))
    s.put(k + "steel_stairs_3m", (-8, 1, -8), 0)
    s.put(k + "gate_console", (3.2, 0, 7.4), 160)
    s.put(k + "valve_wheel", (-3.6, 0, 6.6), 30)
    s.put(k + "energy_canister", (4.6, 0, 6.0))
    s.put(k + "energy_canister", (5.0, 0, 6.35), 40)
    s.put(k + "breaker_box", (13.75, 1.1, 2.0), 90)
    s.put(k + "wall_lever", (13.75, 1.1, 6), 90)
    s.put("props/metal_tool_chest", (-6.5, 0, 5.0), 40)
    s.put("props/barrel_02", (6.9, 0, 3.2), 40)
    s.put("props/barrel_01", (7.5, 0, 3.9), 140)
    for sx in (-1, 1):
        for z in (-6, 6):
            s.spot((sx * 7, 11.4, z), (-90, 0, 0), (0.80, 0.92, 1.0), 9.0, 15, 48, z > 0)
    # Beside it: the tank ring and a run of tunnel
    for i in range(-1, 2):
        s.put(k + "tank_wall_30", (60, 0, 0), i * 30)
        s.put(k + "tunnel_round_8m", (120, 0, i * 8))
    for i in range(3):
        for j in range(4):
            s.put(k + "floor_4x4", (56 + i * 4, 0, -12 + j * 4))
            s.put(k + ("ceiling_4x4_lit" if (i + j) % 2 else "ceiling_4x4"), (56 + i * 4, 4, -12 + j * 4))
    s.light((60, 3, -5), (0.8, 0.92, 1.0), 2.0, 9)
    for i in range(4):
        s.put(k + "corridor_4x4x4", (90, 0, i * 4))
    s.save()


def outpost():
    s = Scene("outpost", "sunrise_clearing")
    k = "industrial/"
    s.water()
    s.ground("terrain_coast", "")
    y = 1.6
    for i in range(6):
        for j in range(3):
            s.put(k + "steel_deck_4x4", (i * 4 - 10, y, j * 4 - 16))
            if (i + j) % 2 == 0:
                s.put(k + "steel_post_4m", (i * 4 - 12, y - 4.1, j * 4 - 18))
    for i in range(6):
        s.put(k + "railing_4m", (i * 4 - 10, y, -17.9))
    s.put(k + "steel_ramp_4x6", (-10, y - 2.5, -3), 0)
    s.put(k + "container_a", (-7, y, -15.6), 4)
    s.put(k + "container_c", (-6.4, y + 2.6, -15.4), -3)
    s.put(k + "container_b", (0.2, y, -16.0), 0)
    s.put(k + "container_open", (8.4, y, -15.0), 200)
    s.put(k + "resonance_beacon", (3.4, y, -9.2), name="Beacon")
    s.put(k + "gate_console", (7.2, y, -9.5), 200)
    s.put(k + "light_mast", (-1.8, y, -12.4), 160)
    s.put(k + "steel_stairs_3m", (11.5, y, -10.5), 0)
    for i in range(2):
        s.put(k + "gantry_leg", (15.5 + i * 0, y - 1, -8 - i * 6), 90)
    s.put(k + "valve_wheel", (0.6, y, -7.4), 40)
    s.put(k + "radio_set", (-3.2, y + 0.46, -8.0), 200)
    s.put("props/wooden_military_crate", (-3.2, y, -8.0), 10)
    s.put("props/barrel_02", (-5.0, y, -8.6), 10)
    s.put("props/barrel_01", (-5.6, y, -8.1), 80)
    s.put("props/portable_generator", (-1.0, y, -11.2), 30)
    s.put(k + "sea_gate_frame", (24, -2, -34), 200)
    s.put(k + "sea_gate_door", (24, 0.5, -34), 200)
    s.save()


def ship():
    s = Scene("ship", "storm_night")
    k = "industrial/"
    s.water(f'size = Vector2(1000, 1000)\ndepth = 60.0\nsea_state = {s.link("res://resources/environments/sea/storm.tres", "Resource")}')
    s.put(k + "ship_hull", (0, 0, 0), name="Hull")
    d = 6.0
    s.put(k + "ship_bridge", (0, d, -20))
    s.put(k + "ship_mast", (0, d, -32))
    s.put(k + "transmitter", (0, d + 9, -33.6), name="Transmitter")
    for i, (x, z, level, kind) in enumerate(((-3.2, 6, 0, "a"), (-3.2, 3.4, 0, "c"), (-3.2, 6, 1, "b"), (3.6, -1, 0, "b"), (3.6, 1.6, 0, "a"), (3.4, 1.6, 1, "c"), (-3.0, -5, 0, "b"), (3.5, 10, 0, "c"))):
        s.put(k + f"container_{kind}", (x, d + level * 2.6, z), 180 if i % 2 else 0)
    s.put(k + "container_open", (-3.2, d, 14), 0)
    s.put(k + "hatch", (0, d, 24))
    for sx in (-1, 1):
        s.put(k + "winch", (sx * 5, d, 33), 180)
        s.put(k + "lifeboat", (sx * 6.7, d, 28), 90 * -sx)
        for z in (-36, 36, 0):
            s.put(k + "bollard", (sx * (6.8 if z > -30 else 4.6), d, z), 90)
        s.put(k + "light_mast", (sx * 7.2, d, 17), 20 * sx)
    s.put(k + "ship_crane", (4.4, d, 20.5), 130)
    s.put("props/wooden_military_crate", (1.6, d, 13.5), 20)
    s.put("props/barrel_02", (0.8, d, 9))
    s.save()


def abyss():
    s = Scene("abyss", "abyss")
    s.water(f'position = Vector3(0, 95, 0)\nsize = Vector2(1000, 1000)\ndepth = 200.0\nunderwater_look = {s.link("res://resources/environments/underwater/abyss.tres", "Resource")}')
    s.ground("terrain_abyss", "shape = 1\nfloor_height = -0.4\n")
    a = "abyss/"
    for i in range(6):
        t = math.radians(i * 60 + 15)
        s.put(a + f"rock_pillar_{'ab'[i % 2]}", (math.sin(t) * 19, 0, math.cos(t) * 19), i * 77)
    for i in range(13):
        t = i / 13 * 360
        r = 50
        s.put(a + f"bowl_cliff_{'ab'[i % 2]}", (math.sin(math.radians(t)) * r, -1, math.cos(math.radians(t)) * r), t, 1.0 + 0.2 * (i % 3))
    rng = random.Random(2)
    for i in range(26):
        t, r = rng.uniform(0, TAU), rng.uniform(33, 41)
        s.put(a + ("rubble_drift" if i % 3 else "abyss_boulder"), (math.sin(t) * r, 0, math.cos(t) * r), rng.uniform(0, 360), rng.uniform(0.7, 1.4))
    for i in range(30):
        t, r = rng.uniform(0, TAU), rng.uniform(26, 40)
        s.put(a + f"glow_stalks_{'ab'[i % 2]}", (math.sin(t) * r, 0, math.cos(t) * r), rng.uniform(0, 360), rng.uniform(0.7, 1.6))
    s.put(a + "vent_chimney_a", (-13, 0, -26), 20, 1.3)
    s.put(a + "vent_chimney_b", (-16.5, 0, -24), 80, 1.2)
    s.put(a + "vent_chimney_a", (28, 0, 12), 200)
    for i in range(6):
        for side in (-1, 1):
            s.put(a + f"giant_rib_{'a' if i in (1, 2, 3) else 'b'}", (10 + side * 5.4 + i * 0.3, 0, -20 - i * 2.8), 0 if side < 0 else 180)
        s.put(a + "giant_vertebra", (10 + i * 0.3, 0.2 if i % 2 else -0.4, -20 - i * 2.8), 5 * i, 1.0, tilt=10 * (i % 3 - 1))
    s.put(a + "giant_skull", (9.5, -0.3, -13.5), 190, 1.2)
    s.put(a + "ancient_column", (-24, -0.5, -8), 0)
    s.put(a + "ancient_column", (-27, -0.5, 2), 20)
    s.put(a + "ancient_column_broken", (-25, -0.5, 11), 60)
    s.put("industrial/ship_bow_wreck", (0, -1.4, -31), 128, 1.0, name="Wreck", tilt=-10)
    s.save()


TAU = math.tau
def reef():
    s = Scene("reef", "sunrise_clearing")
    s.water()
    s.ground("terrain_coast", "shape = 1\nfloor_height = -9.5\n")
    r = "reef/"
    rng = random.Random(7)
    place = lambda name, x, z, y=-9.6, yaw=None, size=1.0, extra="": s.put(r + name, (x, y, z), rng.uniform(0, 360) if yaw is None else yaw, size, extra=extra)
    place("ruin_arch", 0, -14, yaw=0, size=1.0)
    place("ruin_arch_broken", 11, -17, yaw=-20)
    for x, z in ((-7, -9), (-7, -16), (7, -10)):
        place("ruin_column", x, z)
    place("ruin_column_broken_a", 7.4, -4)
    place("ruin_column_broken_b", -8.4, -2.5)
    place("ruin_column_fallen", -3.6, -5.5, yaw=30)
    place("ruin_wall", -12, -19, yaw=15)
    place("ruin_steps", 0, -10.5, yaw=0)
    place("ruin_floor", 0, -7, -9.7, yaw=0)
    place("resonance_shrine", 0, -20, yaw=0)
    for name, x, z, size in (("reef_mound_a", -12, -8, 1.2), ("reef_mound_b", 13, -8, 1.2), ("reef_mound_c", 9, 2, 1.0), ("reef_mound_a", -10, 6, 1.0), ("reef_overhang", 18, -18, 1.3), ("reef_mound_b", -19, -16, 1.6)):
        place(name, x, z, size=size, y=-9.9)
    corals = ["coral_staghorn_a", "coral_staghorn_b", "coral_elkhorn", "coral_table_a", "coral_table_b", "coral_brain_a", "coral_brain_b", "coral_fingers", "coral_lettuce", "sponge_tubes", "sponge_barrel", "anemone", "sea_fan_a", "sea_fan_b"]
    spots = [(-12, -8, 4.0, -8.4), (13, -8, 3.6, -8.0), (9, 2, 4.0, -8.8), (-10, 6, 3.6, -8.6), (0, -4, 6.5, -9.5), (-4, 2, 5.0, -9.5)]
    for i in range(120):
        x, z, reach, y = spots[i % 6]
        a, d = rng.uniform(0, TAU), reach * math.sqrt(rng.random())
        lift = max(0.0, 1 - d / reach) * 1.6 if i % 6 < 4 else 0
        place(rng.choice(corals), x + math.cos(a) * d, z + math.sin(a) * d, y - 0.9 + lift, size=rng.uniform(0.8, 1.9))
    for i in range(26):
        place(rng.choice(["kelp_tall", "kelp_tall", "kelp_medium", "kelp_short"]), rng.uniform(-24, -14), rng.uniform(-14, 4), -9.7, size=rng.uniform(0.9, 1.25))
    for i in range(90):
        place(rng.choice(["seagrass_a", "seagrass_b"]), rng.uniform(-9, 9), rng.uniform(-7, 9), -9.55, size=rng.uniform(0.8, 1.6))
    for x, z, name in ((-4.5, -12.5, "crystal_large"), (-5.2, -11.4, "crystal_medium"), (4.8, -13, "crystal_medium"), (5.6, -12.2, "crystal_small"), (-3.6, -11.6, "crystal_small")):
        place(name, x, z, -9.5)
    s.light((-4.5, -7.6, -11.8), (0.2, 0.85, 1.0), 4.0, 7)
    s.save()


def coast():
    s = Scene("coast", "sunrise_clearing")
    s.water()
    s.ground("terrain_coast", "")
    c, r, p = "coast/", "reef/", "props/"
    s.put(r + "sea_stack_a", (-26, 0, -34), 20)
    s.put(r + "sea_stack_b", (2, 0, -62), 110)
    s.put(r + "sea_arch", (30, 0, -42), -25)
    s.put(r + "sea_stack_c", (62, 0, -20), 70)
    s.put(r + "cliff_wall_a", (-44, 2, 22), 60)
    s.put(r + "cliff_wall_b", (-36, 0, 6), 80)
    s.put(c + "coastal_cliff_01", (30, 2, 62), 185)
    rng = random.Random(11)
    from_shore = lambda x: 8 - math.sin(x * 0.045) * 7
    for i in range(10):
        x = rng.uniform(-24, 30)
        s.put(c + rng.choice(["namaqualand_boulder_02", "namaqualand_boulder_03", "namaqualand_boulder_04", "namaqualand_boulder_05", "rock_moss_set_01_a", "rock_moss_set_01_b", "boulder_01"]), (x, -0.3, from_shore(x) + rng.uniform(-5, 3)), rng.uniform(0, 360), rng.uniform(0.8, 1.5))
    s.put(c + "coast_land_rocks_04", (14, -0.3, 2), 40)
    s.put(c + "coast_rocks_05", (-6, -0.2, 6), 80)
    s.put(c + "dead_tree_trunk_02", (5, 0.75, 14), 25)
    s.put(c + "island_tree_01", (-9, 3.0, 27), 0, 1.4)
    s.put(c + "island_tree_02", (17, 3.2, 28), 90, 1.5)
    for i in range(140):
        x, z = rng.uniform(-24, 30), rng.uniform(24, 36)
        name = rng.choice(["grass_medium_01_a", "grass_medium_01_d", "grass_medium_01_h", "grass_medium_02_a", "grass_medium_02_c", "shrub_02_a", "shrub_03_a", "fern_02_b"])
        s.put(c + name, (x, 1.8 + max(0, z + math.sin(x * 0.045) * 7 - 22) * 0.24, z), rng.uniform(0, 360), rng.uniform(1.2, 2.4))
    s.put(p + "modular_wooden_pier_c", (20, 0.3, 0), 0)
    s.put(p + "ocean_buoy", (12, -0.4, -16), 0)
    s.save()


SCENES = {"reef": reef, "coast": coast, "abyss": abyss, "ship": ship, "facility": facility, "outpost": outpost}

if __name__ == "__main__":
    for key, make in SCENES.items():
        if len(sys.argv) < 2 or key in sys.argv[1:]:
            make()
