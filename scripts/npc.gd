class_name Ped
extends CharacterBody3D
# pedestrian: walks the pavements, fights back when hurt

var game: Node
var model: CharacterModel
var hp := 100.0
var state := "walk"     # walk, angry, fall, getup, dead, flee
var yaw := 0.0
var timer := 0.0
var attack_cool := 0.0
var anger_time := 0.0
var block := Vector2i.ZERO
var corner := 0
var way := 1
var goal := Vector3.ZERO
var flee_from := Vector3.ZERO
var speed := 1.4

func setup(g: Node, kind: String, colors: Dictionary):
	game = g
	collision_layer = 4
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.86
	add_child(cs)
	model = CharacterModel.new()
	add_child(model)
	model.setup(kind, colors)
	speed = randf_range(1.2, 1.8)

func corner_pos(b: Vector2i, k: int) -> Vector3:
	var c: Vector3 = game.city.block_center(b.x, b.y)
	var o := 33.9
	return c + [Vector3(-o, 0, -o), Vector3(o, 0, -o), Vector3(o, 0, o), Vector3(-o, 0, o)][k]

func start_walk(b: Vector2i, k: int, w: int):
	block = b
	corner = k
	way = w
	goal = corner_pos(b, k)

func resume_walk():
	var p := global_position
	var b := Vector2i(clampi(int(floor((p.x + G.HALF) / G.PITCH)), 0, G.BLOCKS - 1), clampi(int(floor((p.z + G.HALF) / G.PITCH)), 0, G.BLOCKS - 1))
	var best := 0
	for k in 4:
		if corner_pos(b, k).distance_squared_to(p) < corner_pos(b, best).distance_squared_to(p):
			best = k
	start_walk(b, best, way)
	state = "walk"

func get_angry():
	if state == "dead":
		return
	anger_time = 25.0
	if state in ["walk", "flee"]:
		state = "angry"

func hit(amount: float, from: Vector3, knock := false):
	if state == "dead":
		return
	hp -= amount
	var away := global_position - from
	away.y = 0
	away = away.normalized()
	anger_time = 25.0
	if hp <= 0:
		state = "dead"
		timer = 12.0
		collision_layer = 0
		yaw = atan2(-away.x, -away.z)
		model.play("die", 0.1)
	elif knock:
		state = "fall"
		timer = 1.6
		yaw = atan2(-away.x, -away.z)
		velocity = away * 6.0 + Vector3(0, 3, 0)
		model.play("fall", 0.1, 1.2, true)
	else:
		if state != "fall" and state != "getup":
			state = "angry"
			attack_cool = 0.7
		velocity = away * 3.0

func flee(from: Vector3):
	if state in ["walk", "flee"]:
		state = "flee"
		flee_from = from
		timer = 6.0

func _physics_process(dt: float):
	var move := Vector3.ZERO
	attack_cool -= dt
	anger_time -= dt
	match state:
		"walk":
			var to := goal - global_position
			to.y = 0
			if to.length() < 0.8:
				_next_corner()
			else:
				move = to.normalized() * speed
				model.play("walk", 0.2, speed / 1.4)
		"flee":
			timer -= dt
			var away := global_position - flee_from
			away.y = 0
			move = away.normalized() * 4.8
			model.play("run")
			if timer <= 0:
				resume_walk()
		"angry":
			var pl = game.player
			var to: Vector3 = pl.global_position - global_position
			to.y = 0
			var d := to.length()
			if anger_time <= 0 or d > 45 or pl.state in ["dead", "swim"]:
				resume_walk()
			else:
				yaw = atan2(to.x, to.z)
				var reach := 2.4 if pl.car else 1.35
				if d > reach:
					move = to / d * 4.4
					if attack_cool < 0.6:
						model.play("run", 0.15, 0.85)
				else:
					if attack_cool <= 0:
						attack_cool = 1.25
						model.play("punch", 0.08, 1.0, true)
						timer = 0.25
					elif attack_cool < 0.7:
						model.play("idle")
				if timer > 0:
					timer -= dt
					if timer <= 0 and d < reach + 0.4:
						anger_time = 20.0
						G.play("punch", -4)
						if pl.car:
							pl.car.damage(2.0)
						else:
							pl.damage(7.0)
		"fall":
			timer -= dt
			if timer <= 0:
				state = "getup"
				timer = 1.0
				model.play("getup", 0.1, 1.0, true)
		"getup":
			timer -= dt
			if timer <= 0:
				if anger_time > 0:
					state = "angry"
				else:
					resume_walk()
		"dead":
			timer -= dt
			if timer <= 0:
				game.remove_ped(self)
				return
	if move != Vector3.ZERO:
		if state != "angry":
			yaw = lerp_angle(yaw, atan2(move.x, move.z), 8.0 * dt)
		velocity.x = move.x
		velocity.z = move.z
		# walk around whatever is in the way
		if is_on_wall():
			var n := get_wall_normal()
			var side := Vector3(-n.z, 0, n.x)
			if side.dot(move) < 0:
				side = -side
			velocity.x = side.x * move.length()
			velocity.z = side.z * move.length()
	else:
		velocity.x = move_toward(velocity.x, 0, 12 * dt)
		velocity.z = move_toward(velocity.z, 0, 12 * dt)
	velocity.y = -1.0 if is_on_floor() and velocity.y <= 0 else velocity.y - 18 * dt
	rotation.y = yaw
	if state != "dead" or not is_on_floor():
		move_and_slide()

func _next_corner():
	# sometimes cross the road to the neighbouring block
	if randf() < 0.3:
		var step: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, 0), Vector2i(-1, 0)][corner] if randf() < 0.5 \
			else [Vector2i(0, -1), Vector2i(0, -1), Vector2i(0, 1), Vector2i(0, 1)][corner]
		var b := block + step
		if b.x >= 0 and b.x < G.BLOCKS and b.y >= 0 and b.y < G.BLOCKS:
			block = b
			corner = corner ^ (1 if step.x != 0 else 3)
			goal = corner_pos(block, corner)
			return
	corner = posmod(corner + way, 4)
	goal = corner_pos(block, corner)
