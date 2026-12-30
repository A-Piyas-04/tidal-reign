"""Writes the shared industrial materials in game/resources/materials/.

    python make_materials.py

Colours and wear are set here once, for every kit that names the material.
"""
import os

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "game"))
NOISE = "water/foam.png"


def texture_path(name):
    if "/" in name:
        return f"res://assets/textures/{name}"
    return f"res://assets/textures/{name.rsplit('_', 1)[0]}/{name}.jpg"


def shader_material(name, shader, **values):
    parts = [f'[ext_resource type="Shader" path="res://shaders/environment/{shader}.gdshader" id="1"]']
    body = []
    for key, value in values.items():
        if isinstance(value, str):
            identity = len(parts) + 1
            parts.append(f'[ext_resource type="Texture2D" path="{texture_path(value)}" id="{identity}"]')
            text = f'ExtResource("{identity}")'
        elif isinstance(value, tuple) and len(value) == 3:
            text = "Color(%g, %g, %g, 1)" % value
        elif isinstance(value, tuple):
            text = "Vector2(%g, %g)" % value
        else:
            text = str(value).lower()
        body.append(f"shader_parameter/{key} = {text}")
    write(name, '[gd_resource type="ShaderMaterial" format=3]\n\n' + "\n".join(parts) + '\n\n[resource]\nshader = ExtResource("1")\n' + "\n".join(body) + "\n")


def write(name, text):
    with open(os.path.join(GAME, "resources", "materials", name + ".tres"), "w", newline="\n") as handle:
        handle.write(text)


# Surfaces: the picture that gives the paint its texture, and its mean brightness.
SURFACES = {
    "painted": ("green_metal_rust", 0.062),
    "plate": ("metal_plate_02", 0.072),
    "tread": ("metal_plate", 0.036),
    "concrete": ("concrete_wall_008", 0.238),
    "floor": ("hangar_concrete_floor", 0.031),
    "rubber": ("rubber_tiles", 0.015),
    "planks": ("weathered_planks", 0.064),
}


def industrial(name, surface, color, **more):
    picture, level = SURFACES[surface]
    values = dict(paint_color=color, detail_albedo=picture + "_diff", detail_normal=picture + "_nor", detail_arm=picture + "_arm",
        detail_level=level, noise_texture=NOISE)
    values.update(more)
    shader_material(name, "industrial", **values)


def glowing(name, color, energy, albedo=(0.9, 0.9, 0.9)):
    write(name, '[gd_resource type="StandardMaterial3D" format=3]\n\n[resource]\n'
        f"albedo_color = Color({albedo[0]}, {albedo[1]}, {albedo[2]}, 1)\nroughness = 0.35\nemission_enabled = true\n"
        f"emission = Color({color[0]}, {color[1]}, {color[2]}, 1)\nemission_energy_multiplier = {energy}\n")


def main():
    # Structure
    industrial("steel_dark", "painted", (0.135, 0.155, 0.18), detail_strength=0.45, roughness=0.52, metallic=0.2, rust_amount=0.04)
    industrial("steel_galvanised", "painted", (0.46, 0.48, 0.49), detail_strength=0.3, roughness=0.42, metallic=0.6, rust_amount=0.08, edge_wear=0.2)
    industrial("steel_worn", "plate", (0.24, 0.25, 0.26), detail_strength=0.7, roughness=0.5, metallic=0.6, rust_amount=0.27)
    industrial("deck_plate", "tread", (0.2, 0.22, 0.235), detail_strength=0.55, uv_scale=1.0, roughness=0.48, metallic=0.5, rust_amount=0.08, normal_strength=1.2)
    industrial("grating", "painted", (0.22, 0.235, 0.25), detail_strength=0.3, roughness=0.5, metallic=0.5, rust_amount=0.1, grating=True)
    # Meridian's colours
    industrial("panel_white", "painted", (0.66, 0.68, 0.67), detail_strength=0.12, roughness=0.42, rust_amount=0.0, grime_amount=0.42, streak_amount=0.5, edge_wear=0.35, normal_strength=0.4, stains_in_world=True)
    industrial("panel_dark", "painted", (0.11, 0.135, 0.165), detail_strength=0.3, roughness=0.5, metallic=0.1, rust_amount=0.03, grime_amount=0.3, normal_strength=0.5, stains_in_world=True)
    industrial("paint_white", "painted", (0.60, 0.62, 0.61), detail_strength=0.25, roughness=0.45, rust_amount=0.05, streak_amount=0.55, normal_strength=0.6)
    industrial("paint_orange", "painted", (0.80, 0.20, 0.03), detail_strength=0.35, roughness=0.45, rust_amount=0.12, grime_amount=0.4)
    industrial("paint_navy", "painted", (0.045, 0.11, 0.19), detail_strength=0.45, roughness=0.5, rust_amount=0.1)
    industrial("paint_teal", "painted", (0.05, 0.24, 0.27), detail_strength=0.5, roughness=0.52, rust_amount=0.13)
    industrial("paint_rust_red", "painted", (0.33, 0.075, 0.045), detail_strength=0.5, roughness=0.56, rust_amount=0.17)
    industrial("hazard_stripes", "painted", (0.85, 0.24, 0.03), detail_strength=0.3, roughness=0.5, rust_amount=0.14, hazard_stripes=True)
    industrial("concrete", "concrete", (0.29, 0.30, 0.30), detail_strength=0.8, roughness=0.9, rust_amount=0.0, edge_wear=0.15, bare_color=(0.4, 0.4, 0.39), stains_in_world=True)
    industrial("floor_rubber", "rubber", (0.10, 0.115, 0.13), detail_strength=0.7, roughness=0.48, rust_amount=0.0, grime_amount=0.35, edge_wear=0.0, stains_in_world=True)
    industrial("floor_concrete", "floor", (0.13, 0.14, 0.145), detail_strength=0.8, roughness=0.5, rust_amount=0.02, grime_amount=0.4, stains_in_world=True)
    industrial("rubber_black", "rubber", (0.022, 0.023, 0.025), detail_strength=0.2, roughness=0.75, rust_amount=0.0, edge_wear=0.0, grime_amount=0.2, normal_strength=0.2)
    industrial("copper", "painted", (0.55, 0.27, 0.13), detail_strength=0.4, roughness=0.36, metallic=0.9, rust_amount=0.05, grime_amount=0.6, bare_color=(0.8, 0.45, 0.25))
    industrial("chrome", "painted", (0.55, 0.57, 0.59), detail_strength=0.15, roughness=0.22, metallic=1.0, rust_amount=0.0, grime_amount=0.35, edge_wear=0.0, normal_strength=0.3)
    industrial("deck_wood", "planks", (0.25, 0.18, 0.12), detail_strength=0.9, roughness=0.8, rust_amount=0.0, edge_wear=0.2, bare_color=(0.4, 0.33, 0.25))
    industrial("lettering", "painted", (0.75, 0.77, 0.76), detail_strength=0.3, roughness=0.6, rust_amount=0.16, streak_amount=0.3, edge_wear=0.0)
    # The ship: the same paints, bigger patches of weather
    industrial("hull_navy", "plate", (0.04, 0.065, 0.10), detail_strength=0.35, uv_scale=1.0, roughness=0.5, rust_amount=0.26, streak_amount=0.7)
    industrial("hull_red", "plate", (0.28, 0.05, 0.035), detail_strength=0.4, roughness=0.65, rust_amount=0.32, streak_amount=0.6)
    industrial("wreck_steel", "plate", (0.10, 0.10, 0.10), detail_strength=0.8, roughness=0.85, rust_amount=0.62, grime_amount=0.8, streak_amount=0.8)
    industrial("ship_deck", "painted", (0.10, 0.155, 0.15), detail_strength=0.7, roughness=0.55, rust_amount=0.14, grime_amount=0.6)
    industrial("ship_white", "painted", (0.62, 0.64, 0.63), detail_strength=0.25, roughness=0.45, rust_amount=0.05, streak_amount=0.4, normal_strength=0.6)
    industrial("rope", "planks", (0.42, 0.33, 0.21), detail_strength=0.5, roughness=0.95, rust_amount=0.0, edge_wear=0.0)
    glowing("window_lit", (1.0, 0.68, 0.34), 1.5, (0.3, 0.25, 0.2))
    # Light and glass
    shader_material("beacon_glow", "rune_glow", color=(1.0, 0.33, 0.07), energy=3.4, flow_speed=1.6)
    shader_material("core_glow", "rune_glow", color=(0.1, 0.72, 1.0), energy=2.2, flow_speed=1.2)
    shader_material("canister_glow", "rune_glow", color=(1.0, 0.36, 0.08), energy=2.6, flow_speed=1.0)
    shader_material("screen_cyan", "screen")
    glowing("light_white", (0.82, 0.93, 1.0), 3.2)
    glowing("light_cyan", (0.1, 0.8, 1.0), 2.6, (0.1, 0.4, 0.5))
    glowing("light_amber", (1.0, 0.45, 0.08), 3.0, (0.6, 0.25, 0.05))
    glowing("light_red", (1.0, 0.09, 0.03), 3.4, (0.5, 0.05, 0.02))
    glowing("light_green", (0.15, 1.0, 0.45), 2.0, (0.05, 0.4, 0.2))
    write("glass", '[gd_resource type="StandardMaterial3D" format=3]\n\n[resource]\ntransparency = 1\nalbedo_color = Color(0.35, 0.62, 0.68, 0.16)\n'
        "metallic_specular = 0.8\nroughness = 0.04\nrim_enabled = true\nrim = 0.6\nrim_tint = 0.2\n")
    # The abyss
    natural = dict(noise_texture=NOISE, water_height=1000.0, wet_reach=0.0)
    shader_material("vent_rock", "rock", rock_albedo="low_tide_rocks_diff", rock_normal="low_tide_rocks_nor", rock_scale=0.4, rock_tint=(0.42, 0.42, 0.46), rock_saturation=0.2,
        normal_strength=1.5, top_albedo="aerial_beach_01_diff", top_amount=0.0, growth_amount=0.25, growth_color_a=(0.42, 0.38, 0.30), growth_color_b=(0.34, 0.17, 0.10), hot_color=(1.0, 0.3, 0.07), hot_energy=4.0, **natural)
    shader_material("bone", "rock", rock_albedo="rock_boulder_dry_diff", rock_normal="rock_boulder_dry_nor", rock_scale=0.45, rock_tint=(0.8, 0.8, 0.76), rock_saturation=0.35,
        normal_strength=0.5, top_albedo="aerial_beach_01_diff", top_scale=0.2, top_tint=(0.6, 0.68, 0.76), top_start=0.86, top_amount=0.55, **natural)
    shader_material("glow_flesh", "glow_flesh")
    print("materials written")


if __name__ == "__main__":
    main()
