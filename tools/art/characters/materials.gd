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


static func build(id: String, tex: Callable) -> Dictionary:
	var t := func(name: String) -> Texture2D: return tex.call(name)
	var out: Dictionary = {}
	var weave := {"weave_normal": t.call("weave_normal.png"), "weave_height": t.call("weave_height.png")}
	var leather := {"weave_normal": t.call("leather_normal.png"), "weave_height": t.call("leather_height.png")}
	if id.begins_with("hero"):
		out["skin_head"] = make("skin", {"albedo_map": t.call(id + "_head_albedo.png"), "normal_map": t.call(id + "_head_normal.png"),
			"surface_map": t.call(id + "_head_surface.png")})
		out["skin_body"] = make("skin", {"albedo_map": t.call(id + "_body_albedo.png"), "roughness_scale": 0.5})
		out["suit"] = make("suit", {"normal_map": t.call(id + "_suit_normal.png"), "mask_map": t.call(id + "_suit_mask.png")}.merged(weave))
		out["leather"] = make("suit", {"weave_tiling": 9.0, "weave_strength": 0.55, "base_roughness": 0.36, "sheen": 0.2,
			"base_color": Color(0.085, 0.125, 0.235), "deep_color": Color(0.06, 0.09, 0.18), "seam_color": Color(0.085, 0.125, 0.235)}.merged(leather))
		out["leather_arm"] = make("suit", {"weave_tiling": 7.0, "weave_strength": 0.5, "base_roughness": 0.36, "sheen": 0.2,
			"base_color": Color(0.085, 0.125, 0.235), "deep_color": Color(0.06, 0.09, 0.18), "seam_color": Color(0.085, 0.125, 0.235)}.merged(leather))
		out["suit_lining"] = make("suit", {"base_color": Color(0.05, 0.085, 0.19), "deep_color": Color(0.04, 0.07, 0.16), "seam_color": Color(0.05, 0.085, 0.19), "weave_strength": 0.0, "sheen": 0.0})
		out["sole"] = make("suit", {"base_color": Color(0.07, 0.08, 0.11), "deep_color": Color(0.05, 0.06, 0.09), "seam_color": Color(0.07, 0.08, 0.11), "weave_strength": 0.0, "base_roughness": 0.75, "sheen": 0.0})
		out["silver"] = make("silver", {"brushed": t.call("brushed.png"), "brushed_normal": t.call("brushed_normal.png")})
		out["glow"] = make("glow", {"water_light": t.call("water_light.png")})
		out["glow_swirl"] = make("glow", {"water_light": t.call("water_light.png"), "flow_tiling": Vector2(1.0, 0.22)})
		var hair := {"strands": t.call("hair_strands.png"), "strand_normal": t.call("hair_normal.png"),
			"root_color": Color(0.08, 0.08, 0.135), "tip_color": Color(0.112, 0.112, 0.185), "shine_color": Color(0.60, 0.61, 0.76), "under_color": Color(0.33, 0.34, 0.50)}
		out["hair"] = make("hair", hair)
		out["hair_cap"] = make("hair", hair.merged({"solid": 1.0}))
		out["eyes"] = make("eye", {"albedo_map": t.call("eye_albedo.png")})
		out["eyebrows"] = cards(t.call(id + "_eyebrows.png"), Color(0.20, 0.18, 0.24))
		out["eyelashes"] = cards(t.call(id + "_eyelashes.png"), Color(0.1, 0.1, 0.12))
	return out
