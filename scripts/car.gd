class_name Car
extends CharacterBody3D
# every vehicle: traffic AI, player driving, damage, fire and explosion

var type := "v_sedan"
var meta := {}
var game: Node
var hp := 100.0
var speed := 0.0
var yaw := 0.0
var mode := "parked"      # ai, player, parked, held, burning, wreck
var model: Node3D
var door: Node3D
var door_home := Vector3.ZERO
var wheels := []
var wheel_spin := 0.0
var front_wheels := []
var driver: CharacterModel
var driver_colors := {}
var steer := 0.0
var wheel_turn := 0.0
var throttle := 0.0
var brake := 0.0
var burn_time := 0.0
var wreck_time := 0.0
var door_open := 0.0
var door_target := 0.0
var smoke: CPUParticles3D
var fire: CPUParticles3D
var engine: AudioStreamPlayer
var crash_cool := 0.0
var beams: Node3D
var headlamp: SpotLight3D
var exhaust: CPUParticles3D
var tyre_smoke: Array = []
var paint := Color.TRANSPARENT
var _source := {}
static var _beam_mesh: ArrayMesh
static var _pool_mesh: ArrayMesh
# AI route
var path: Array[Vector3] = []
var node_ij := Vector2i.ZERO
var dir := Vector2i(0, 1)
var cruise := 9.0
var stuck := 0.0
var ghost := 0.0
var water_time := 0.0

func setup(t: String, g: Node):
	type = t
	game = g
	meta = G.vehicle_meta[t]
	collision_layer = 2
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.6
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(meta.width, 1.2, meta.length - 0.2)
	cs.shape = box
	cs.position.y = 0.75
	add_child(cs)
	# two small spheres under the car let it climb the beach without snagging
	for z in [-meta.length * 0.3, meta.length * 0.3]:
		var s := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.3
		s.shape = sp
		s.position = Vector3(0, 0.3, z)
		add_child(s)
	model = G.scene(t).instantiate()
	add_child(model)
	for ch in model.find_children("*", "MeshInstance3D", true, false):
		if ch.name.begins_with("Door"):
			door = ch
			door_home = ch.position
		elif ch.name.begins_with("Wheel"):
			wheels.append(ch)
			if ch.name.begins_with("WheelF"):
				front_wheels.append(ch)
	_apply_meshes({})
	_headlight_beams()

# every part becomes a single surface (plus glass); traffic cars come in many colours
func set_paint(c: Color):
	paint = c
	_apply_meshes({"paint": c})

func _apply_meshes(colors: Dictionary):
	for ch in model.find_children("*", "MeshInstance3D", true, false):
		if not _source.has(ch):
			_source[ch] = ch.mesh
		ch.mesh = G.merged(_source[ch], colors)
		ch.visibility_range_end = 320.0

# volumetric cones and the patch of road they light up
func _headlight_beams():
	if not _beam_mesh:
		_beam_mesh = _cone()
		_pool_mesh = _road_patch()
	beams = Node3D.new()
	add_child(beams)
	var lx: float = meta.lamp_x
	for x in ([-lx, lx] if lx > 0.0 else [0.0]):
		var m := MeshInstance3D.new()
		m.mesh = _beam_mesh
		m.position = Vector3(x, meta.lamp_y, meta.front)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beams.add_child(m)
	var patch := MeshInstance3D.new()
	patch.mesh = _pool_mesh
	patch.position = Vector3(0, 0.09, meta.front)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.add_child(patch)
	beams.visible = false

static func _cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p0 := Vector3(cos(a) * 0.08, sin(a) * 0.08, 0)
		var p1 := Vector3(cos(b) * 0.08, sin(b) * 0.08, 0)
		var q0 := Vector3(cos(a) * 1.3, sin(a) * 0.8 - 0.2, 8.0)
		var q1 := Vector3(cos(b) * 1.3, sin(b) * 0.8 - 0.2, 8.0)
		for v in [p0, q0, q1, p0, q1, p1]:
			st.set_normal(Vector3(v.x, v.y, 0).normalized())
			st.add_vertex(v)
	var m := st.commit()
	m.surface_set_material(0, G._shader("beam", {"color": Color("fff0c8"), "strength": 0.2, "length_axis": 1.0, "reach": 8.0}, 2))
	return m

static func _road_patch() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-4, 0, 0), Vector3(4, 0, 0), Vector3(4, 0, 13), Vector3(-4, 0, 0), Vector3(4, 0, 13), Vector3(-4, 0, 13)]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	var m := st.commit()
	m.surface_set_material(0, G._shader("pool", {"color": Color("fff0c8"), "centre": Vector2(0, 6.0), "radius": 5.5}, 2))
	return m

func _effects():
	var lights_on: bool = game.day.night > 0.3 and mode in ["ai", "player", "held"]
	beams.visible = lights_on
	var mine := mode == "player"
	if mine and not exhaust:
		exhaust = FX.make(Color(0.6, 0.62, 0.66, 0.35), 18, 0.9, 1.2, 0.18)
		add_child(exhaust)
		exhaust.position = Vector3(0.45, 0.35, -meta.length / 2 - 0.1)
		for x in [-meta.width / 2 + 0.2, meta.width / 2 - 0.2]:
			var t := FX.make(Color(0.85, 0.85, 0.88, 0.5), 22, 0.8, 1.6, 0.35)
			add_child(t)
			t.position = Vector3(x, 0.15, -meta.length * 0.32)
			tyre_smoke.append(t)
		headlamp = SpotLight3D.new()
		headlamp.light_color = Color("fff0c8")
		headlamp.light_energy = 3.0
		headlamp.spot_range = 24.0
		headlamp.spot_angle = 34.0
		add_child(headlamp)
		headlamp.position = Vector3(0, 1.0, meta.front)
		headlamp.rotation = Vector3(-0.12, PI, 0)
	if exhaust:
		exhaust.emitting = mine
		headlamp.visible = mine and lights_on
		var sliding := mine and absf(speed) > 12.0 and (brake > 0 or absf(steer) > 0.5)
		for t in tyre_smoke:
			t.emitting = sliding

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func right() -> Vector3:
	return Vector3(-cos(yaw), 0, sin(yaw))

func door_point() -> Vector3:
	var d = meta.door
	return global_position + Basis(Vector3.UP, yaw) * Vector3(d[0], 0, d[2])

func seat_local() -> Vector3:
	var s = meta.seat
	return Vector3(s[0], minf(0.2, meta.height - 1.66), s[2])

func set_driver(colors: Dictionary, kind: String):
	remove_driver()
	driver = CharacterModel.new()
	add_child(driver)
	driver.setup(kind, colors)
	driver.position = seat_local()
	driver.play("sit", 0.0)
	driver_colors = colors.duplicate()
	driver_colors["kind"] = kind

func remove_driver():
	if driver:
		driver.queue_free()
		driver = null

func damage(amount: float):
	if mode == "wreck" or mode == "burning":
		return
	hp = maxf(0.0, hp - amount)
	if hp < 40.0 and not smoke:
		smoke = game.make_particles(Color(0.2, 0.2, 0.2, 0.7), 16, 1.6, 2.0, 0.35)
		add_child(smoke)
		smoke.position = Vector3(0, 1.1, meta.length * 0.38)
	if hp <= 0.0:
		mode = "burning"
		burn_time = 3.0
		fire = game.make_particles(Color(1.0, 0.45, 0.05, 0.9), 28, 0.7, 2.6, 0.45)
		add_child(fire)
		fire.position = Vector3(0, 1.0, meta.length * 0.3)
		game.on_car_burning(self)

func explode():
	mode = "wreck"
	wreck_time = 25.0
	beams.visible = false
	speed = 0.0
	remove_driver()
	var black := G.flat_mat(Color("17150f"))
	for ch in model.find_children("*", "MeshInstance3D", true, false):
		ch.material_override = black
	if door:
		door.rotation = Vector3(0, 1.3, 0.2)
	velocity = Vector3(0, 6, 0)
	game.on_car_exploded(self)

func _physics_process(dt: float):
	crash_cool -= dt
	_effects()
	match mode:
		"ai":
			_drive_ai(dt)
		"player":
			_drive_player(dt)
		"burning":
			burn_time -= dt
			speed = move_toward(speed, 0, 6 * dt)
			if burn_time <= 0:
				explode()
				return
		"wreck":
			wreck_time -= dt
			if wreck_time <= 0:
				game.remove_car(self)
				return
		_:
			speed = move_toward(speed, 0, (20.0 if mode == "held" else 5.0) * dt)
	door_open = move_toward(door_open, door_target, dt * 3.0)
	if door and mode != "wreck":
		if type == "v_cng":
			door.position.z = door_home.z - door_open * 0.9
		else:
			door.rotation.y = door_open * 1.15
	var sunk := global_position.y < -1.5
	if sunk:
		water_time += dt
		speed = move_toward(speed, 0, 14 * dt)
		if water_time > 1.0:
			game.on_car_sunk(self)
	rotation.y = yaw
	var want := forward() * speed
	velocity.x = want.x
	velocity.z = want.z
	if is_on_floor() and velocity.y <= 0:
		velocity.y = -1.0
	else:
		velocity.y -= 18.0 * dt
	if sunk:
		velocity.y = maxf(velocity.y, -1.2)
	# parked cars far from anyone can sleep
	if mode in ["parked", "wreck"] and absf(speed) < 0.05 and is_on_floor():
		return
	var before := velocity
	move_and_slide()
	for k in get_slide_collision_count():
		var col := get_slide_collision(k)
		var n := col.get_normal()
		if absf(n.y) > 0.6:
			continue
		var other = col.get_collider()
		var rel := before
		if other is Car:
			rel -= other.forward() * other.speed
		var impact := -rel.dot(n)
		if impact > 5.0 and crash_cool <= 0.0:
			crash_cool = 0.5
			damage((impact - 5.0) * 1.8)
			FX.burst(game, col.get_position(), Color(1.0, 0.75, 0.3, 1.0), 16, 0.5, 7.0, 0.07, true)
			if other is Car:
				other.damage((impact - 5.0) * 1.8)
				other.speed += (-n).dot(other.forward()) * impact * 0.45
			speed *= -0.2
			if mode == "player":
				G.play("crash", -6)
				if impact > 16:
					game.player.damage((impact - 16) * 1.2)
		elif impact > 1.0:
			speed *= 0.93
	var spin := speed * dt / float(meta.wheel_radius)
	wheel_spin = fposmod(wheel_spin + spin, TAU)
	for w in wheels:
		var turn := -wheel_turn * 0.45 if w in front_wheels else 0.0
		w.basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, wheel_spin)
	if mode in ["player", "ai"] and absf(speed) > 3.0:
		game.run_over(self)

func _drive_player(dt: float):
	var top: float = G.CAR_TYPES[type].max
	var acc: float = G.CAR_TYPES[type].acc
	if hp < 30:
		top *= 0.7
	if water_time > 0.2:
		throttle = 0.0
	# ease off in tight turns so the car does not run wide
	var limit := top * (1.0 - 0.35 * absf(wheel_turn))
	if throttle > 0:
		if speed > limit:
			speed = move_toward(speed, limit, 6.0 * dt)
		else:
			speed = move_toward(speed, limit, acc * dt if speed >= 0 else 18.0 * dt)
	elif brake > 0:
		speed = move_toward(speed, -5.0, (22.0 if speed > 0 else 4.0) * dt)
	else:
		speed = move_toward(speed, 0, 6.5 * dt)
	# the buttons are on/off, so turn the wheel gradually and centre it quickly
	wheel_turn = move_toward(wheel_turn, steer, (3.2 if steer != 0.0 and steer * wheel_turn >= 0.0 else 7.0) * dt)
	var grip := clampf(absf(speed) / 4.0, 0.0, 1.0)
	var rate := lerpf(1.9, 1.15, clampf((absf(speed) - 6.0) / 14.0, 0.0, 1.0))
	yaw -= wheel_turn * rate * grip * signf(speed) * dt
	if engine:
		engine.pitch_scale = 0.8 + absf(speed) / top * 1.6

# ---- traffic: keep left, follow road grid ----
func start_route(ij: Vector2i, d: Vector2i):
	node_ij = ij
	dir = d
	path.clear()
	_extend()

static func lane_offset(d: Vector2i) -> Vector3:
	return Vector3(d.y, 0, -d.x) * 2.75

func _corner(ij: Vector2i) -> Vector3:
	return Vector3(G.road_coord(ij.x), 0, G.road_coord(ij.y))

func _extend():
	var next := node_ij + dir
	var opts := []
	for d in [dir, dir, Vector2i(dir.y, -dir.x), Vector2i(-dir.y, dir.x)]:
		var n: Vector2i = next + d
		if n.x >= 0 and n.x <= G.BLOCKS and n.y >= 0 and n.y <= G.BLOCKS:
			opts.append(d)
	var nd: Vector2i = opts.pick_random() if not opts.is_empty() else -dir
	var a := Vector3(dir.x, 0, dir.y)
	var b := Vector3(nd.x, 0, nd.y)
	var c := _corner(next)
	var start := c - a * 9.0 + lane_offset(dir)
	var end := c + b * 9.0 + lane_offset(nd)
	path.append(start)
	if nd != dir:
		var ctrl := c + lane_offset(dir) + lane_offset(nd)
		for t in [0.25, 0.5, 0.75]:
			path.append(start.lerp(ctrl, t).lerp(ctrl.lerp(end, t), t))
	path.append(end)
	node_ij = next
	dir = nd

func _drive_ai(dt: float):
	while path.size() < 3:
		_extend()
	var to := path[0] - global_position
	to.y = 0
	if to.length() < 2.2:
		path.pop_front()
		return
	var want := atan2(to.x, to.z)
	var diff := wrapf(want - yaw, -PI, PI)
	yaw += clampf(diff, -2.6 * dt, 2.6 * dt)
	var target := cruise if absf(diff) < 0.35 else 4.5
	ghost -= dt
	var blocked: bool = ghost <= 0.0 and game.blocked_ahead(self)
	if blocked:
		target = 0.0
		stuck += dt
		if stuck > 7.0:
			ghost = 2.5
			stuck = 0.0
	else:
		stuck = 0.0
	speed = move_toward(speed, target, (18.0 if blocked else 5.0) * dt)
	if driver:
		driver.visible = global_position.distance_squared_to(game.player.global_position) < 4900.0
