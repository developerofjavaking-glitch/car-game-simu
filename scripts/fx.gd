class_name FX
extends RefCounted
# soft-sprite particle systems

static var _mats := {}

static func _mat(additive: bool) -> StandardMaterial3D:
	if not _mats.has(additive):
		var m := StandardMaterial3D.new()
		m.albedo_texture = G.tex("soft")
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mats[additive] = m
	return _mats[additive]

static func make(col: Color, amount: int, life: float, speed: float, size: float, additive := false, gravity := 0.6, spread := 20.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size) * 2.6
	q.material = _mat(additive)
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = spread
	p.gravity = Vector3(0, gravity, 0)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.angle_max = 360
	var ramp := Gradient.new()
	ramp.set_color(0, col)
	ramp.set_color(1, Color(col.r * 0.6, col.g * 0.5, col.b * 0.5, 0.0))
	p.color_ramp = ramp
	p.layers = 1 << (Reflector.HIDDEN_LAYER - 1)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

static func burst(parent: Node, at: Vector3, col: Color, amount: int, life: float, speed: float, size: float, additive := false, gravity := -9.0, spread := 70.0):
	var p := make(col, amount, life, speed, size, additive, gravity, spread)
	p.one_shot = true
	p.explosiveness = 0.95
	parent.add_child(p)
	p.global_position = at
	parent.get_tree().create_timer(life + 0.5, false).timeout.connect(p.queue_free)
