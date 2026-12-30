extends "build_persistent.gd"
## Writes the long-lived effects of the burning, sinking ship in
## game/scenes/effects/persistent/. Same use as build_effects.gd.


func _initialize() -> void:
	wanted = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(MESHES)
	_shader_material("flame", "flame", {"flow_texture": "flow"})
	_shader_material("foam_field", "foam_field", {"foam_texture": "res://assets/textures/water/foam.png"})
	_shader_material("smoke_puff", "soft_sprite", {"albedo_texture": "smoke_puff", "sheet": Vector2i(4, 4), "play_sheet": false, "self_light": 0.04, "soft_distance": 0.9})
	_deck_fire()
	_smoke_column()
	_spark_loop()
	_sinking_foam()
	quit()


## Upright cards for the flame shader: big tongues in the middle, small ones round it.
func _flame_cards() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards: Array[Vector4] = [
		Vector4(0.0, 0.0, 1.95, 0.13), Vector4(-0.34, 0.22, 1.5, 0.71), Vector4(0.40, 0.12, 1.4, 0.39),
		Vector4(-0.62, -0.2, 0.95, 0.27), Vector4(0.70, -0.24, 0.85, 0.55)]
	for i in cards.size():
		var card := cards[i]
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.set_uv2(Vector2(card.z, card.w))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(card.x, 0.0, card.y))
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.add_index(i * 4 + index)
	var mesh := tool.commit()
	ResourceSaver.save(mesh, MESHES + "flame_cards.res")
	mesh.take_over_path(MESHES + "flame_cards.res")
	return mesh


func _deck_fire() -> void:
	if not start("deck_fire", "deck_fire_effect"):
		return
	var effect := holder as DeckFireEffect
	effect.flames = piece("Flames", _flame_cards(), "flame")
	effect.flames.custom_aabb = AABB(Vector3(-2, -0.3, -2), Vector3(4, 4.2, 4))
	effect.smoke = stream("Smoke", "smoke_puff", {"amount": 10, "life": 2.6, "speed": Vector2(1.3, 2.0), "spread": 9.0, "gravity": 0.35, "ball": 0.35, "scale": Vector2(1.1, 1.9), "color": Color(0.03, 0.027, 0.027, 0.72), "late": Color(0.05, 0.05, 0.052, 0.45), "fade": Vector2(0.15, 0.45), "grow": Vector2(0.45, 1.6), "at": Vector3(0.1, 1.5, 0)})
	(effect.smoke.process_material as ParticleProcessMaterial).gravity = Vector3(0.9, 0.35, 0.3)
	effect.embers = stream("Embers", "glow_dot", {"amount": 20, "life": 1.7, "speed": Vector2(1.0, 2.8), "spread": 20.0, "gravity": 0.8, "ball": 0.6, "turbulence": 1.6, "scale": Vector2(0.018, 0.045), "color": Color(1.0, 0.55, 0.18), "late": Color(1.0, 0.22, 0.05), "fade": Vector2(0.05, 0.5), "at": Vector3(0, 0.4, 0)})
	effect.steam = sprites("Steam", "mist", {"amount": 14, "life": 1.6, "speed": Vector2(1.0, 3.0), "spread": 40.0, "damping": 1.5, "gravity": 1.2, "ball": 0.7, "scale": Vector2(0.9, 1.7), "color": Color(0.86, 0.9, 0.93, 0.5), "fade": Vector2(0.06, 0.3), "grow": Vector2(0.5, 1.9), "explosive": 0.6})
	effect.light = glow(Color(1.0, 0.48, 0.16), 3.2, 7.5)
	effect.light.position.y = 1.3
	effect.light.shadow_enabled = false
	effect.light.distance_fade_enabled = true
	effect.light.distance_fade_begin = 60.0
	finish()


func _smoke_column() -> void:
	if not start("smoke_column", "smoke_column_effect"):
		return
	var effect := holder as SmokeColumnEffect
	effect.smoke = stream("Smoke", "smoke_puff", {"amount": 84, "life": 15.0, "vary": 0.12, "speed": Vector2(4.2, 5.2), "spread": 5.0, "damping": 0.16, "ball": 0.9, "scale": Vector2(14.0, 20.0), "color": Color(0.030, 0.028, 0.029, 0.96), "late": Color(0.055, 0.056, 0.06, 0.8), "fade": Vector2(0.03, 0.62), "at": Vector3(0, 0.6, 0)})
	var process := effect.smoke.process_material as ParticleProcessMaterial
	# The wind takes hold as the smoke rises, so the column bends rather than tilts.
	process.gravity = Vector3(0.27, 0.0, 0.10)
	process.angular_velocity_min = -5.0
	process.angular_velocity_max = 5.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.16))
	grow.add_point(Vector2(0.25, 0.45))
	grow.add_point(Vector2(1, 1))
	var texture := CurveTexture.new()
	texture.curve = grow
	process.scale_curve = texture
	effect.smoke.preprocess = 15.0
	effect.smoke.fixed_fps = 30
	effect.smoke.draw_order = GPUParticles3D.DRAW_ORDER_REVERSE_LIFETIME
	effect.smoke.visibility_aabb = AABB(Vector3(-20, -4, -20), Vector3(75, 85, 60))
	finish()


func _spark_loop() -> void:
	if not start("spark_burst_loop", "spark_loop_effect"):
		return
	var effect := holder as SparkLoopEffect
	var falling := sprites("Sparks", "glow_streak", {"amount": 64, "life": 0.95, "speed": Vector2(1.5, 6.0), "spread": 52.0, "gravity": -8.5, "damping": 0.8, "quad": Vector2(0.014, 0.12), "align": true, "color": Color(1.0, 0.70, 0.34), "late": Color(1.0, 0.38, 0.1), "fade": Vector2(0.0, 0.45), "explosive": 0.75})
	var arc := sprites("Arc", "glow_dot", {"amount": 3, "life": 0.12, "scale": Vector2(0.10, 0.30), "ball": 0.05, "color": Color(0.45, 0.72, 1.0, 0.3), "fade": Vector2(0.0, 0.3), "explosive": 0.5})
	var wisp := sprites("Wisp", "mist", {"amount": 3, "life": 1.1, "speed": Vector2(0.3, 0.8), "spread": 25.0, "gravity": 0.5, "scale": Vector2(0.2, 0.42), "color": Color(0.42, 0.44, 0.47, 0.28), "grow": Vector2(0.5, 1.9)})
	effect.sparks = [falling, arc, wisp]
	flash(Color(0.75, 0.88, 1.0), 2.4, 4.5, 0.14, Vector3(0, 0.15, 0))
	effect.flash = holder.get_node("Flash")
	finish()


func _sinking_foam() -> void:
	if not start("sinking_foam", "sinking_foam_effect"):
		return
	var effect := holder as SinkingFoamEffect
	var disc := surface("foam_disc", 72, 22, func(u: float, v: float) -> Vector3:
		return Vector3(cos(u * TAU) * maxf(v, 0.001), 0.0, sin(u * TAU) * maxf(v, 0.001)))
	effect.field = piece("Field", disc, "foam_field")
	effect.spray = sprites("Spray", "spray_column", {"amount": 14, "life": 1.3, "vary": 0.2, "scale": Vector2(1.8, 4.4), "lift": 0.38, "color": Color(1, 1, 1, 0.9), "fade": Vector2(0.0, 0.8)})
	effect.spray.one_shot = false
	effect.spray.local_coords = false
	effect.spray.visibility_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 16, 80))
	effect.bubbles = stream("Bubbles", "bubble", {"amount": 420, "life": 2.6, "speed": Vector2(0.8, 2.4), "spread": 25.0, "gravity": 0.8, "turbulence": 0.9, "scale": Vector2(0.06, 0.32), "color": Color(0.86, 0.97, 1.0, 0.8), "fade": Vector2(0.05, 0.7)})
	effect.bubbles.emitting = false
	effect.bubbles.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 20, 80))
	(effect.bubbles.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	finish()
