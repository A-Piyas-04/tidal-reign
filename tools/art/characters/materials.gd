extends RefCounted
## Builds the material set of a character. The preview tool calls this with
## loose files, assemble.gd with imported textures.

const SHADERS := "res://assets/characters/shared/shaders/"


static func make(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + shader + ".gdshader")
	for key: String in params:
		if params[key] != null:
			m.set_shader_parameter(key, params[key])
	return m


static func cards(texture: Texture2D, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.3
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.alpha_antialiasing_edge = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.75
	m.metallic_specular = 0.2
	return m


## Black cloth, deep crimson and violet leather, dark steel and bright lines.
static func _storm(out: Dictionary, weave: Dictionary) -> void:
	var paint := func(key: String, base: Color, deep: Color, seam: Color, sheen: Color, more: Dictionary = {}) -> void:
		var values := {"base_color": base, "deep_color": deep, "seam_color": seam, "sheen_color": sheen}.merged(more)
		for name: String in values:
			(out[key] as ShaderMaterial).set_shader_parameter(name, values[name])
	var black := Color(0.052, 0.046, 0.066)
	var wine := Color(0.235, 0.030, 0.098)
	paint.call("suit", black, Color(0.03, 0.026, 0.04), Color(0.36, 0.05, 0.17), Color(0.55, 0.25, 0.60), {"base_roughness": 0.55})
	paint.call("leather", wine, Color(0.13, 0.016, 0.075), wine, Color(0.8, 0.25, 0.5), {"base_roughness": 0.34, "sheen": 0.3})
	paint.call("leather_arm", black, Color(0.03, 0.026, 0.04), black, Color(0.55, 0.25, 0.60))
	paint.call("suit_lining", Color(0.04, 0.03, 0.05), Color(0.03, 0.02, 0.04), Color(0.04, 0.03, 0.05), Color(0.3, 0.2, 0.3))
	out["cape"] = make("suit", {"base_color": Color(0.205, 0.022, 0.100), "deep_color": Color(0.10, 0.012, 0.075), "seam_color": Color(0.205, 0.022, 0.100), "sheen_color": Color(0.75, 0.25, 0.62),
		"sheen": 0.5, "base_roughness": 0.7, "specular": 0.3, "weave_tiling": 26.0, "weave_strength": 0.7}.merged(weave))
	(out["silver"] as ShaderMaterial).set_shader_parameter("metal_color", Color(0.30, 0.285, 0.34))
	for key: String in ["glow", "glow_swirl"]:
		(out[key] as ShaderMaterial).set_shader_parameter("idle_energy", 1.9)
		(out[key] as ShaderMaterial).set_shader_parameter("active_energy", 4.0)


static func build(id: String, tex: Callable) -> Dictionary:
	var t := func(name: String) -> Texture2D: return tex.call(name)
	var out: Dictionary = {}
	var weave := {"weave_normal": t.call("weave_normal.png"), "weave_height": t.call("weave_height.png")}
	var leather := {"weave_normal": t.call("leather_normal.png"), "weave_height": t.call("leather_height.png")}
	if id.begins_with("hero"):
		# Her costumes share one skin.
		var her := id.begins_with("hero_female")
		var body := "hero_female" if her else "hero_male"
		out["skin_head"] = make("skin", {"albedo_map": t.call(body + "_head_albedo.png"), "normal_map": t.call(body + "_head_normal.png"),
			"surface_map": t.call(body + "_head_surface.png"), "grain_normal": t.call("skin_grain_normal.png"), "grain_tiling": 12.0, "grain_strength": 0.20 if her else 0.42})
		out["skin_body"] = make("skin", {"albedo_map": t.call(body + "_body_albedo.png"), "normal_map": t.call(body + "_body_normal.png") if her else null, "grain_strength": 0.24 if her else 0.42, "thinness": 0.0 if her else 1.0, "roughness_scale": 0.66, "grain_normal": t.call("skin_grain_normal.png"), "grain_tiling": 17.0})
		out["suit"] = make("suit", {"normal_map": t.call(id + "_suit_normal.png"), "mask_map": t.call(id + "_suit_mask.png")}.merged(weave)
			.merged({"base_roughness": 0.60, "specular": 0.42, "weave_strength": 1.0, "even_weave": 1.0, "seam_strength": 0.85, "seam_color": Color(0.20, 0.36, 0.62)} if her else {}))
		out["leather"] = make("suit", {"weave_tiling": 9.0, "weave_strength": 0.30 if her else 0.55, "base_roughness": 0.44 if her else 0.36, "sheen": 0.2,
			"base_color": Color(0.085, 0.125, 0.235), "deep_color": Color(0.06, 0.09, 0.18), "seam_color": Color(0.085, 0.125, 0.235)}.merged(leather))
		out["leather_arm"] = make("suit", {"weave_tiling": 7.0, "weave_strength": 0.5, "base_roughness": 0.36, "sheen": 0.2,
			"base_color": Color(0.085, 0.125, 0.235), "deep_color": Color(0.06, 0.09, 0.18), "seam_color": Color(0.085, 0.125, 0.235)}.merged(leather))
		out["suit_lining"] = make("suit", {"base_color": Color(0.05, 0.085, 0.19), "deep_color": Color(0.04, 0.07, 0.16), "seam_color": Color(0.05, 0.085, 0.19), "weave_strength": 0.0, "sheen": 0.0})
		out["sole"] = make("suit", {"base_color": Color(0.07, 0.08, 0.11), "deep_color": Color(0.05, 0.06, 0.09), "seam_color": Color(0.07, 0.08, 0.11), "weave_strength": 0.0, "base_roughness": 0.75, "sheen": 0.0})
		out["silver"] = make("silver", {"brushed": t.call("brushed.png"), "brushed_normal": t.call("brushed_normal.png")})
		out["glow"] = make("glow", {"water_light": t.call("water_light.png")})
		out["glow_swirl"] = make("glow", {"water_light": t.call("water_light.png"), "flow_tiling": Vector2(1.0, 0.22)})
		var hair := {"strands": t.call("hair_strands.png"), "strand_normal": t.call("hair_normal.png"),
			"root_color": Color(0.065, 0.065, 0.11), "tip_color": Color(0.092, 0.092, 0.152), "shine_color": Color(0.60, 0.61, 0.76), "under_color": Color(0.33, 0.34, 0.50)}
		out["hair"] = make("hair", hair)
		out["hair_cap"] = make("hair", hair.merged({"solid": 1.0}))
		if id == "hero_male_storm":
			_storm(out, weave)
		out["eyes"] = make("eye", {"albedo_map": t.call("eye_albedo.png")})
		out["eyelashes"] = cards(t.call(body + "_eyelashes.png"), Color(0.1, 0.1, 0.12))
	else:
		var detail := {"detail_map": t.call("armor_detail.png"), "detail_normal": t.call("armor_normal.png")}
		out["op_suit"] = make("suit", {"base_color": Color(0.105, 0.115, 0.13), "deep_color": Color(0.07, 0.077, 0.088), "seam_color": Color(0.105, 0.115, 0.13),
			"sheen_color": Color(0.45, 0.50, 0.58), "sheen": 0.25, "base_roughness": 0.62, "weave_tiling": 34.0}.merged(weave))
		out["op_armor"] = make("armor", {"paint_color": Color(0.215, 0.225, 0.24)}.merged(detail))
		out["op_polymer"] = make("armor", {"paint_color": Color(0.10, 0.105, 0.115), "metal_color": Color(0.22, 0.225, 0.235), "wear": 0.4, "paint_roughness": 0.70}.merged(detail))
		out["op_metal"] = make("armor", {"paint_color": Color(0.24, 0.245, 0.26), "metal_color": Color(0.62, 0.62, 0.64), "metal": 0.85, "paint_roughness": 0.42}.merged(detail))
		out["visor"] = make("visor", {"glass_color": Color(0.30, 0.115, 0.02), "brightness": 0.5})
		out["op_glow"] = make("visor", {"brightness": 2.4, "warning_brightness": 5.0, "edge_light": 0.0})
	return out
