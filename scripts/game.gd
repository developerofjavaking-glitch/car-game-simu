extends Node3D

var city: City
var player: Player
var ui: TouchUI
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := 0.28
var look_idle := 0.0
var cars: Array = []
var peds: Array = []
var rng := RandomNumberGenerator.new()
var spawn_timer := 0.0
var shake := 0.0

var day: DayCycle
var mirror: Reflector
var birds: Flock
var fish: Flock
var rays: ColorRect
var fx_timer := 0.0

func _ready():
	rng.randomize()
	day = DayCycle.new()
	add_child(day)
	city = City.new()
	add_child(city)
	ui = TouchUI.new()
	ui.game = self
	player = Player.new()
	add_child(player)
	player.setup(self)
	add_child(ui)
	cam = Camera3D.new()
	cam.fov = 68
	cam.far = 1100
	add_child(cam)
	cam.make_current()
	_effects()
	var start := start_point()
	player.global_position = start
	city.update_around(start)
	city.process_queue(999)
	spawn_car("v_sport", Vector3(start.x - 4.2, 0.05, start.z + 5), 0.0)
	_populate(true)
	_update_camera(1.0, true)

func _effects():
	var q: Dictionary = G.QUALITY[G.quality]
	mirror = Reflector.new()
	mirror.plane_y = G.WATER_Y
	add_child(mirror)
	city.water_material.set_shader_parameter("reflection", mirror.get_texture())
	birds = Flock.new()
	add_child(birds)
	birds.setup(false, q.birds)
	fish = Flock.new()
	add_child(fish)
	fish.setup(true, q.fish)
	fish.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	rays = ColorRect.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rays.gdshader")
	rays.material = m
	rays.visible = false
	layer.add_child(rays)

func _update_effects(dt: float):
	var q: Dictionary = G.QUALITY[G.quality]
	var p := player.global_position
	var coast := maxf(absf(p.x), absf(p.z))
	var at_sea := coast > G.CITY - 90.0
	mirror.follow(cam, q.planar and at_sea and cam.global_position.y > G.WATER_Y)
	city.water_material.set_shader_parameter("planar", 1.0 if mirror.active else 0.0)
	# birds circle above the player, fish gather off the nearest shore
	fx_timer -= dt
	if Vector2(birds.home.x - p.x, birds.home.z - p.z).length() > 90.0:
		birds.relocate(Vector3(p.x, 26.0, p.z + 30.0))
	birds.visible = day.night < 0.85
	var near_water := coast > G.CITY - 30.0
	fish.visible = near_water
	if near_water:
		var out := Vector3(signf(p.x), 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z))
		var home := p + out * 8.0
		if maxf(absf(home.x), absf(home.z)) < G.CITY + 30.0:
			home += out * (G.CITY + 30.0 - maxf(absf(home.x), absf(home.z)))
		home.y = G.WATER_Y - 0.7
		if fish.home.distance_to(home) > 25.0:
			fish.relocate(home)
	# sun shafts when the low sun is on screen
	var strength := 0.0
	if q.rays and day.glow_amount > 0.25:
		var sun_pos := cam.global_position + day.sun_dir * 500.0
		if not cam.is_position_behind(sun_pos):
			var uv := cam.unproject_position(sun_pos) / get_viewport().get_visible_rect().size
			if uv.x > -0.4 and uv.x < 1.4 and uv.y > -0.4 and uv.y < 1.4:
				strength = day.glow_amount * (1.0 - smoothstep(0.75, 1.0, day.night))
				rays.material.set_shader_parameter("sun_uv", uv)
				rays.material.set_shader_parameter("tint", day.sun_color)
	if city.lights_on != (day.night > 0.2):
		city.set_lights(day.night > 0.2)
	rays.visible = strength > 0.01
	rays.material.set_shader_parameter("strength", strength)

func start_point() -> Vector3:
	# pavement beside the central junction
	return Vector3(G.road_coord(12) + 6.8, 0.05, G.road_coord(12) + 20.0)

# ---------------- population ----------------
func spawn_car(type: String, pos: Vector3, yaw: float) -> Car:
	var c := Car.new()
	add_child(c)
	c.setup(type, self)
	c.global_position = pos
	c.yaw = yaw
	c.rotation.y = yaw
	cars.append(c)
	return c

func spawn_traffic(near: bool) -> bool:
	var p := player.global_position
	for attempt in 20:
		var d: Vector2i = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)].pick_random()
		var i := clampi(int(round((p.x + G.HALF) / G.PITCH)) + rng.randi_range(-2, 2), 0, G.BLOCKS)
		var j := clampi(int(round((p.z + G.HALF) / G.PITCH)) + rng.randi_range(-2, 2), 0, G.BLOCKS)
		var n := Vector2i(i, j) + d
		if n.x < 0 or n.x > G.BLOCKS or n.y < 0 or n.y > G.BLOCKS:
			continue
		var pos := Vector3(G.road_coord(i), 0.05, G.road_coord(j)) + Vector3(d.x, 0, d.y) * rng.randf_range(14, 66) + Car.lane_offset(d)
		var dist := pos.distance_to(p)
		if dist < (14.0 if near else 55.0) or dist > 170.0:
			continue
		if cars.any(func(c): return c.global_position.distance_to(pos) < 10):
			continue
		var c := spawn_car(G.CAR_TYPES.keys().pick_random(), pos, atan2(d.x, d.y))
		c.mode = "ai"
		if c.type in ["v_sedan", "v_hatch", "v_suv"] and rng.randf() < 0.75:
			c.set_paint([Color("c22f2f"), Color("2f6fd0"), Color("e8e8e4"), Color("2e3338"), Color("8a2be2"), Color("0f8b8d"), Color("b7bcc4")].pick_random())
		c.cruise = rng.randf_range(7.5, 11.5)
		c.start_route(Vector2i(i, j), d)
		c.speed = c.cruise * 0.7
		var kind: String = ["char_male", "char_female"].pick_random()
		c.set_driver(CharacterModel.random_colors(rng), kind)
		return true
	return false

func spawn_ped(near: bool) -> bool:
	var p := player.global_position
	for attempt in 20:
		var b := Vector2i(int(floor((p.x + G.HALF) / G.PITCH)) + rng.randi_range(-1, 1), int(floor((p.z + G.HALF) / G.PITCH)) + rng.randi_range(-1, 1))
		if b.x < 0 or b.x >= G.BLOCKS or b.y < 0 or b.y >= G.BLOCKS:
			continue
		var k := rng.randi() % 4
		var w := 1 if rng.randf() < 0.5 else -1
		var ped := Ped.new()
		ped.game = self
		var a: Vector3 = ped.corner_pos(b, k)
		var z: Vector3 = ped.corner_pos(b, posmod(k + w, 4))
		var pos := a.lerp(z, rng.randf())
		var dist := pos.distance_to(p)
		if dist < (6.0 if near else 40.0) or dist > 110.0:
			ped.free()
			continue
		add_child(ped)
		ped.setup(self, ["char_male", "char_female"].pick_random(), CharacterModel.random_colors(rng))
		ped.global_position = pos + Vector3(0, 0.05, 0)
		ped.start_walk(b, posmod(k + w, 4), w)
		peds.append(ped)
		return true
	return false

func _populate(near := false):
	var q: Dictionary = G.QUALITY[G.quality]
	var p := player.global_position
	for c in cars.duplicate():
		if c == player.car or c == player.target_car:
			continue
		var d: float = c.global_position.distance_to(p)
		if d > 230 or c.global_position.y < -8:
			remove_car(c)
	for ped in peds.duplicate():
		if ped.global_position.distance_to(p) > 150:
			remove_ped(ped)
	var ai := cars.filter(func(c): return c.mode == "ai").size()
	var want: int = q.cars - ai
	for i in (want if near else mini(want, 2)):
		spawn_traffic(near)
	want = q.peds - peds.size()
	for i in (want if near else mini(want, 2)):
		spawn_ped(near)

func remove_car(c):
	if c == player.car:
		return
	cars.erase(c)
	c.queue_free()

func remove_ped(p):
	peds.erase(p)
	p.queue_free()

func eject_driver(c: Car):
	var colors := c.driver_colors.duplicate()
	var kind: String = colors.kind
	colors.erase("kind")
	c.remove_driver()
	var ped := Ped.new()
	add_child(ped)
	ped.setup(self, kind, colors)
	var spot := c.door_point() + c.forward() * 1.1
	ped.global_position = spot + Vector3(0, 0.15, 0)
	peds.append(ped)
	ped.hit(8.0, c.global_position, true)
	ped.timer = 2.0

# ---------------- interactions ----------------
func blocked_ahead(c: Car) -> bool:
	var f := c.forward()
	var r := c.right()
	var reach := 5.0 + c.speed * 0.8
	for o in cars:
		if o == c:
			continue
		var d: Vector3 = o.global_position - c.global_position
		var ahead := d.dot(f)
		if ahead > 0 and ahead < reach + 2.0 and absf(d.dot(r)) < 2.0:
			return true
	for o in peds + [player]:
		if o == player and (player.car or player.state == "entering"):
			continue
		if o is Ped and o.state == "dead":
			continue
		var d: Vector3 = o.global_position - c.global_position
		var ahead := d.dot(f)
		if ahead > 0 and ahead < reach and absf(d.dot(r)) < 1.6:
			return true
	return false

func _inside(c: Car, p: Vector3) -> bool:
	var d := p - c.global_position
	return absf(d.dot(c.forward())) < c.meta.length / 2 + 0.45 and absf(d.dot(c.right())) < c.meta.width / 2 + 0.35 and absf(d.y) < 1.4

func run_over(c: Car):
	var spd := absf(c.speed)
	for ped in peds:
		if ped.state in ["dead", "fall"] or not _inside(c, ped.global_position):
			continue
		ped.hit(spd * 5.0, c.global_position, true)
		G.play("punch")
		c.speed *= 0.85
		c.damage(spd * 0.15)
	if player.state == "foot" and spd > 4.0 and _inside(c, player.global_position):
		player.damage(spd * 2.2)
		player.knock_down(c.forward() * spd * 0.7 + Vector3(0, 3, 0))
		c.speed *= 0.6

func player_punch():
	var f := Vector3(sin(player.yaw), 0, cos(player.yaw))
	var p := player.global_position
	for ped in peds:
		var d: Vector3 = ped.global_position - p
		if ped.state != "dead" and d.length() < 1.7 and f.dot(d.normalized()) > 0.35:
			ped.hit(22.0, p)
			G.play("punch")
			# one bystander comes to help
			for other in peds:
				if other != ped and other.global_position.distance_to(p) < 7:
					other.get_angry()
					break
			return
	for c in cars:
		if _inside(c, p + f * 0.9):
			c.damage(4.0)
			G.play("punch")
			if c.driver and c.mode == "ai":
				c.cruise = 13.0
			return

func on_car_burning(c: Car):
	if player.car == c:
		ui.message("GET OUT! The car is on fire!")
	for ped in peds:
		if ped.global_position.distance_to(c.global_position) < 18:
			ped.flee(c.global_position)

const KILL_RADIUS := 7.0
const HURT_RADIUS := 16.0

static func blast_damage(d: float) -> float:
	if d <= KILL_RADIUS:
		return 1000.0
	if d >= HURT_RADIUS:
		return 0.0
	return 75.0 * (1.0 - (d - KILL_RADIUS) / (HURT_RADIUS - KILL_RADIUS)) + 8.0

func on_car_exploded(c: Car):
	var p := c.global_position
	_explosion_fx(p)
	var pd := player.global_position.distance_to(p)
	G.play("boom", clampf(4.0 - pd * 0.3, -40.0, 2.0))
	shake = clampf(1.2 - pd / 50.0, 0.0, 1.0)
	if player.car == c or player.target_car == c and player.state == "entering":
		player.damage(1000.0)
	else:
		player.damage(blast_damage(pd))
	for ped in peds:
		var d: float = ped.global_position.distance_to(p)
		if d < HURT_RADIUS:
			ped.hit(blast_damage(d), p, true)
	for o in cars:
		if o != c:
			var d: float = o.global_position.distance_to(p)
			if d < HURT_RADIUS:
				o.damage(minf(70.0, blast_damage(d)))

func on_car_sunk(c: Car):
	c.throttle = 0.0
	if player.car == c:
		player.exit_car()
		ui.message("The car sank. Swim back!")

func make_particles(col: Color, amount: int, life: float, rise: float, size: float, additive := false) -> CPUParticles3D:
	return FX.make(col, amount, life, rise, size, additive)

func _explosion_fx(at: Vector3):
	var up := at + Vector3(0, 1, 0)
	FX.burst(self, up, Color(1.0, 0.5, 0.08, 1.0), 45, 0.8, 11.0, 1.1, true, 0.5, 110.0)
	FX.burst(self, up, Color(1.0, 0.85, 0.35, 1.0), 20, 0.45, 7.0, 1.3, true, 0.5, 120.0)
	FX.burst(self, up, Color(0.1, 0.1, 0.1, 0.85), 30, 2.6, 6.0, 1.4, false, 0.8, 60.0)
	FX.burst(self, up, Color(1.0, 0.7, 0.25, 1.0), 40, 1.3, 16.0, 0.09, true, -14.0, 80.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 6
	l.omni_range = 22
	add_child(l)
	l.global_position = at + Vector3(0, 2, 0)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.7)
	tw.tween_callback(l.queue_free)

func nearest_car() -> Car:
	var best: Car = null
	var bd := 3.6
	for c in cars:
		if c.mode in ["wreck", "burning"] or c.water_time > 0.0:
			continue
		var d: float = minf(c.door_point().distance_to(player.global_position), c.global_position.distance_to(player.global_position) - 0.6)
		if d < bd:
			bd = d
			best = c
	return best

func respawn_player():
	var p := player.global_position
	var i := clampi(int(round((p.x + G.HALF) / G.PITCH)), 0, G.BLOCKS)
	var j := clampi(int(round((p.z + G.HALF) / G.PITCH)), 0, G.BLOCKS - 1)
	for ped in peds:
		ped.anger_time = 0
	var pos := Vector3(G.road_coord(i) + 6.8, 0.1, G.road_coord(j) + 24)
	city.update_around(pos)
	city.process_queue(999)
	player.respawn(pos)

# ---------------- frame ----------------
func _physics_process(dt: float):
	city.update_around(player.global_position)
	city.process_queue(1)
	spawn_timer -= dt
	if spawn_timer <= 0:
		spawn_timer = 0.8
		_populate()
	if ui.consume("car"):
		if player.state == "driving":
			player.exit_car()
		elif player.state == "foot":
			var c := nearest_car()
			if c:
				player.enter(c)
	if ui.consume("punch"):
		player.punch()

func _process(dt: float):
	_update_camera(dt)
	_update_effects(dt)

func _update_camera(dt: float, snap := false):
	var look: Vector2 = ui.take_look()
	cam_yaw = wrapf(cam_yaw - look.x * 0.006, -PI, PI)
	cam_pitch = clampf(cam_pitch + look.y * 0.004, -0.15, 1.2)
	look_idle = 0.0 if look != Vector2.ZERO else look_idle + dt
	var driving := player.state == "driving" and is_instance_valid(player.car)
	var focus := player.global_position + Vector3(0, 1.5, 0)
	var dist := 4.8
	if driving:
		focus = player.car.global_position + Vector3(0, 1.7, 0)
		dist = 7.5 + absf(player.car.speed) * 0.06
		if look_idle > 0.8 and absf(player.car.speed) > 2.0:
			var target: float = player.car.yaw + (PI if player.car.speed < -1 else 0.0)
			cam_yaw = lerp_angle(cam_yaw, target, 1.0 - exp(-4.5 * dt))
	elif player.state == "swim":
		focus.y = 0.3
		dist = 5.5
	var back := Vector3(-sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
	var want := focus + back * dist
	var q := PhysicsRayQueryParameters3D.create(focus, want, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		want = hit.position.lerp(focus, 0.08)
	if want.y < G.WATER_Y + 0.4:
		want.y = G.WATER_Y + 0.4
	cam.global_position = want if snap or hit else cam.global_position.lerp(want, 1.0 - exp(-18.0 * dt))
	if shake > 0:
		cam.global_position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * shake * 0.6
		shake = maxf(0.0, shake - dt * 1.5)
	cam.look_at(focus, Vector3.UP)
