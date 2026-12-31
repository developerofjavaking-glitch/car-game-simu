class_name Player
extends CharacterBody3D

var game: Node
var model: CharacterModel
var shape: CollisionShape3D
var hp := 100.0
var state := "foot"      # foot, swim, entering, driving, exiting, down, dead
var car: Car = null
var target_car: Car = null
var yaw := 0.0
var timer := 0.0
var step := 0
var calm := 0.0
var punch_time := 0.0
var punch_done := true
var from_pos := Vector3.ZERO
var splash_timer := 0.0

func setup(g: Node):
	game = g
	collision_layer = 8
	collision_mask = 1 | 2 | 4
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.88
	add_child(shape)
	model = CharacterModel.new()
	add_child(model)
	model.setup(G.character)

func damage(amount: float):
	if state == "dead" or amount <= 0:
		return
	hp = maxf(0.0, hp - amount)
	calm = 0.0
	game.ui.flash_hurt()
	if hp <= 0:
		die()

func die():
	if state == "dead":
		return
	hp = 0.0
	if target_car and is_instance_valid(target_car):
		if target_car.mode == "held":
			target_car.mode = "parked"
		target_car.door_target = 0
		target_car = null
	if car:
		_leave_car_state()
		global_position += Vector3(0, 0.3, 0)
	state = "dead"
	timer = 4.5
	shape.disabled = true
	model.visible = true
	model.play("die", 0.1, 1.0, true)
	game.ui.show_dead(true)

func respawn(pos: Vector3):
	hp = 100.0
	state = "foot"
	car = null
	target_car = null
	shape.disabled = false
	global_position = pos
	velocity = Vector3.ZERO
	model.play("idle", 0.0, 1.0, true)
	game.ui.show_dead(false)

func _leave_car_state():
	if car:
		car.throttle = 0
		car.brake = 0
		car.steer = 0
		car.wheel_turn = 0
		car.door_target = 0
		if car.mode in ["player", "held"]:
			car.mode = "parked"
		if car.engine:
			car.engine.queue_free()
			car.engine = null
	car = null
	shape.set_deferred("disabled", false)

func _physics_process(dt: float):
	calm += dt
	if calm > 8.0 and state != "dead":
		hp = minf(100.0, hp + 3.0 * dt)
	match state:
		"foot", "swim":
			_move(dt)
		"entering":
			_entering(dt)
		"driving":
			_driving(dt)
		"exiting":
			timer -= dt
			if timer <= 0:
				state = "foot"
				if target_car and is_instance_valid(target_car):
					target_car.door_target = 0
				target_car = null
		"down":
			timer -= dt
			if timer <= 0:
				if step == 0:
					step = 1
					timer = 1.0
					model.play("getup", 0.1, 1.0, true)
				else:
					state = "foot"
			velocity = Vector3(move_toward(velocity.x, 0, 8 * dt), velocity.y - 18 * dt, move_toward(velocity.z, 0, 8 * dt))
			move_and_slide()
		"dead":
			timer -= dt
			if timer <= 0:
				game.respawn_player()
	rotation.y = yaw

func knock_down(push: Vector3):
	if state != "foot":
		return
	state = "down"
	step = 0
	timer = 1.0
	velocity = push
	model.play("fall", 0.1, 1.3, true)

func punch():
	if state != "foot" or punch_time > 0:
		return
	punch_time = 0.5
	punch_done = false
	model.play("punch", 0.06, 1.0, true)

func _move(dt: float):
	var input: Vector2 = game.ui.move_vector()
	var cam_yaw: float = game.cam_yaw
	var f := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var r := Vector3(-cos(cam_yaw), 0, sin(cam_yaw))
	var wish := f * -input.y + r * input.x
	var mag := minf(1.0, wish.length())
	if mag > 0.05:
		wish = wish.normalized()
		yaw = lerp_angle(yaw, atan2(wish.x, wish.z), 12.0 * dt)
	var ground := G.ground_height(global_position)
	if state == "foot" and ground < -2.0 and global_position.y < -1.9:
		state = "swim"
		G.play("splash")
		FX.burst(game, Vector3(global_position.x, G.WATER_Y + 0.1, global_position.z), Color(0.85, 0.95, 1.0, 0.9), 34, 0.9, 5.0, 0.18, false, -11.0, 45.0)
		velocity.y *= 0.2
	elif state == "swim" and ground > -1.9:
		state = "foot"
		global_position.y = ground + 0.05
	if state == "swim":
		var sp := 3.2 if mag > 0.9 or game.ui.held("run") else 2.0
		velocity.x = wish.x * sp * mag
		velocity.z = wish.z * sp * mag
		var level := -2.05 if mag > 0.1 else -2.35
		velocity.y = clampf((level - global_position.y) * 4.0, -3.0, 3.0)
		model.play("swim" if mag > 0.1 else "tread", 0.3, 1.0)
		splash_timer -= dt
		if mag > 0.1 and splash_timer <= 0:
			splash_timer = 0.28
			FX.burst(game, Vector3(global_position.x, G.WATER_Y + 0.05, global_position.z), Color(0.85, 0.95, 1.0, 0.7), 8, 0.5, 2.2, 0.12, false, -8.0, 50.0)
		shape.disabled = false
		move_and_slide()
		return
	var run: bool = game.ui.held("run") or mag > 0.92
	var spd := 0.0
	if mag > 0.05:
		spd = 6.2 if run else 2.6
	if punch_time > 0:
		punch_time -= dt
		spd *= 0.2
		if not punch_done and punch_time < 0.24:
			punch_done = true
			game.player_punch()
	velocity.x = wish.x * spd
	velocity.z = wish.z * spd
	if is_on_floor():
		if game.ui.consume("jump"):
			velocity.y = 6.0
			model.play("jump", 0.08, 1.0, true)
		elif velocity.y <= 0:
			velocity.y = -1.0
	else:
		game.ui.consume("jump")
		velocity.y -= 18.0 * dt
	move_and_slide()
	if punch_time <= 0 and (is_on_floor() and velocity.y <= 0):
		if spd > 4.0:
			model.play("run", 0.15)
		elif spd > 0.1:
			model.play("walk", 0.15, 1.6)
		else:
			model.play("idle", 0.2)

# ---------------- getting into and out of cars ----------------
func enter(c: Car):
	if state != "foot":
		return
	target_car = c
	if c.mode in ["ai", "parked"]:
		c.mode = "held"
	state = "entering"
	step = 0
	timer = 0.35
	from_pos = global_position
	shape.disabled = true
	model.play("walk", 0.1, 2.0)

func _cancel_enter():
	state = "foot"
	shape.disabled = false
	target_car = null

func _entering(dt: float):
	var c := target_car
	if not is_instance_valid(c) or c.mode in ["wreck", "burning"]:
		_cancel_enter()
		return
	timer -= dt
	var door := c.door_point()
	var inward := -c.right() if c.right().dot(c.global_position - door) < 0 else c.right()
	var face := atan2(inward.x, inward.z)
	match step:
		0:    # walk to the door
			global_position = from_pos.lerp(door, clampf(1.0 - timer / 0.35, 0.0, 1.0))
			yaw = lerp_angle(yaw, face, 10 * dt)
			if timer <= 0:
				step = 1
				timer = 0.55
				c.door_target = 1.0
				G.play("door")
				model.play("door", 0.1, 1.6, true)
		1:    # pull the door open, throw the driver out
			global_position = door - c.forward() * 0.25
			yaw = face
			if timer <= 0:
				step = 2
				timer = 0.45
				if c.driver:
					game.eject_driver(c)
					timer = 0.7
		2:    # climb in
			if timer <= 0:
				step = 3
				timer = 0.35
				from_pos = global_position
				model.play("sit", 0.3)
		3:
			var seat: Vector3 = c.global_transform * c.seat_local()
			global_position = from_pos.lerp(seat, clampf(1.0 - timer / 0.35, 0.0, 1.0))
			yaw = lerp_angle(yaw, c.yaw, 12 * dt)
			if timer <= 0:
				car = c
				target_car = null
				c.door_target = 0
				c.mode = "player"
				c.speed = 0
				c.engine = AudioStreamPlayer.new()
				c.engine.stream = G.sound("engine")
				c.engine.volume_db = -14
				c.add_child(c.engine)
				c.engine.play()
				state = "driving"
				game.cam_yaw = c.yaw

func _driving(_dt: float):
	if not is_instance_valid(car) or car.mode == "wreck":
		_leave_car_state()
		state = "foot"
		return
	global_position = car.global_transform * car.seat_local()
	yaw = car.yaw
	car.throttle = 1.0 if game.ui.held("gas") else 0.0
	car.brake = 1.0 if game.ui.held("brake") else 0.0
	car.steer = game.ui.steer_value()
	if car.mode == "burning":
		car.throttle = 0.0

func exit_car():
	if state != "driving" or not is_instance_valid(car):
		return
	var c := car
	var fast := absf(c.speed)
	var spot := c.door_point()
	if _blocked(spot):
		spot = c.global_position * 2.0 - spot
		spot.y = c.global_position.y
	if _blocked(spot):
		spot = c.global_position + Vector3(0, c.meta.height + 0.1, 0)
	c.door_target = 1.0
	G.play("door")
	_leave_car_state()
	c.door_target = 1.0
	target_car = c
	global_position = spot + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO
	state = "exiting"
	timer = 0.5
	model.play("idle", 0.1)
	if fast > 7.0:
		damage((fast - 7.0) * 1.5)
		if state != "dead":
			state = "foot"
			c.door_target = 0
			target_car = null
			knock_down(c.forward() * fast * 0.4 + Vector3(0, 2, 0))

func _blocked(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	q.shape = s
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
	q.collision_mask = 1 | 2
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
