class_name TouchUI
extends CanvasLayer
# multi-touch controls, HUD, minimap, pause and death screens

var game: Node
var pad: Control
var fingers := {}        # finger index -> role
var joy_origin := Vector2.ZERO
var joy := Vector2.ZERO
var look := Vector2.ZERO
var pressed := {}
var forced := {}         # used by the automatic test
var hurt := 0.0
var msg := ""
var msg_time := 0.0
var dead_panel: Control
var pause_panel: Control

func _ready():
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)
	dead_panel = _panel(Color(0.35, 0, 0, 0.55), "YOU DIED", [])
	pause_panel = _panel(Color(0, 0, 0, 0.6), "PAUSED", [["RESUME", _resume], ["LOBBY", _to_lobby]])

func _panel(col: Color, title: String, buttons: Array) -> Control:
	var bg := ColorRect.new()
	bg.color = col
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	bg.add_child(box)
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 72)
	box.add_child(l)
	for b in buttons:
		var bt := Button.new()
		bt.text = b[0]
		bt.custom_minimum_size = Vector2(320, 80)
		bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bt.add_theme_font_size_override("font_size", 32)
		bt.pressed.connect(b[1])
		box.add_child(bt)
	bg.visible = false
	add_child(bg)
	return bg

func _resume():
	pause_panel.visible = false
	get_tree().paused = false

func _to_lobby():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")

func _pause():
	_release_all()
	pause_panel.visible = true
	get_tree().paused = true

func show_dead(on: bool):
	dead_panel.visible = on

func flash_hurt():
	hurt = 0.5

func message(t: String):
	msg = t
	msg_time = 3.0

# ---------------- layout ----------------
func buttons() -> Dictionary:
	var s := pad.size
	var w := s.x
	var h := s.y
	var out := {"pause": [Vector2(w - 50, 46), 32.0, "II"], "time": [Vector2(w - 360, 46), 34.0, "TIME"]}
	var p: Player = game.player
	if p.state == "driving":
		out["left"] = [Vector2(120, h - 140), 78.0, "<"]
		out["right"] = [Vector2(300, h - 140), 78.0, ">"]
		out["gas"] = [Vector2(w - 115, h - 170), 82.0, "GAS"]
		out["brake"] = [Vector2(w - 295, h - 110), 70.0, "BRAKE"]
		out["car"] = [Vector2(w - 120, h - 370), 54.0, "EXIT"]
	elif p.state != "dead":
		out["run"] = [Vector2(w - 290, h - 100), 60.0, "RUN"]
		if p.state == "foot":
			out["jump"] = [Vector2(w - 120, h - 130), 72.0, "JUMP"]
			out["punch"] = [Vector2(w - 160, h - 300), 62.0, "PUNCH"]
			if game.nearest_car():
				out["car"] = [Vector2(w - 330, h - 250), 58.0, "CAR"]
	return out

func _input(e: InputEvent):
	if pause_panel.visible:
		return
	if e is InputEventScreenTouch:
		var at: Vector2 = e.position
		if e.pressed:
			var role := ""
			var b := buttons()
			for k in b:
				if at.distance_to(b[k][0]) < b[k][1] * 1.15:
					role = k
					break
			if role == "":
				if at.x < pad.size.x * 0.42 and at.y > pad.size.y * 0.3 and game.player.state != "driving":
					role = "joy"
					joy_origin = at
					joy = Vector2.ZERO
				else:
					role = "look"
			fingers[e.index] = role
			pressed[role] = true
			if role == "pause":
				_pause()
			elif role == "time":
				message(game.day.next_preset())
		else:
			if fingers.get(e.index, "") == "joy":
				joy = Vector2.ZERO
			fingers.erase(e.index)
	elif e is InputEventScreenDrag:
		var role: String = fingers.get(e.index, "")
		if role == "joy":
			joy = ((e.position - joy_origin) / 90.0).limit_length(1.0)
		elif role == "look":
			look += e.relative
	elif e is InputEventKey and e.pressed and not e.echo:
		var map := {KEY_SPACE: "jump", KEY_E: "car", KEY_F: "punch"}
		if map.has(e.physical_keycode):
			pressed[map[e.physical_keycode]] = true
		if e.physical_keycode == KEY_ESCAPE:
			_pause()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_all()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_pause()

func _release_all():
	fingers.clear()
	joy = Vector2.ZERO
	pressed.clear()

func held(n: String) -> bool:
	if forced.get(n, false) or n in fingers.values():
		return true
	var keys := {"run": KEY_SHIFT, "gas": KEY_W, "brake": KEY_S, "left": KEY_A, "right": KEY_D}
	return keys.has(n) and Input.is_physical_key_pressed(keys[n])

func consume(n: String) -> bool:
	if pressed.get(n, false):
		pressed[n] = false
		return true
	return false

func move_vector() -> Vector2:
	if forced.has("move"):
		return forced.move
	var k := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return k.limit_length(1.0) if k != Vector2.ZERO else joy

func steer_value() -> float:
	return float(held("right")) - float(held("left"))

func take_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l

# ---------------- drawing ----------------
func _process(dt: float):
	hurt = maxf(0.0, hurt - dt)
	msg_time -= dt
	pad.queue_redraw()

func _text(at: Vector2, t: String, size: int, col := Color.WHITE):
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	pad.draw_string_outline(f, at + Vector2(-w / 2, size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.7))
	pad.draw_string(f, at + Vector2(-w / 2, size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _bar(at: Vector2, v: float, col: Color, label: String):
	pad.draw_rect(Rect2(at, Vector2(300, 26)), Color(0, 0, 0, 0.55))
	pad.draw_rect(Rect2(at + Vector2(3, 3), Vector2(294 * clampf(v / 100.0, 0, 1), 20)), col)
	_text(at + Vector2(150, 13), "%s %d" % [label, int(ceil(v))], 18)

func _draw_pad():
	if not game or not game.player or not game.cam:
		return
	var p: Player = game.player
	if hurt > 0:
		pad.draw_rect(Rect2(Vector2.ZERO, pad.size), Color(0.8, 0, 0, hurt * 0.5))
	_bar(Vector2(24, 24), p.hp, Color("e74c3c"), "HEALTH")
	if p.car and is_instance_valid(p.car):
		_bar(Vector2(24, 58), p.car.hp, Color("f39c12") if p.car.hp > 35 else Color("c0392b"), "CAR")
		_text(Vector2(pad.size.x / 2, pad.size.y - 40), "%d km/h" % int(absf(p.car.speed) * 3.6), 34)
	var b := buttons()
	for k in b:
		var c: Vector2 = b[k][0]
		var r: float = b[k][1]
		var on := held(k)
		pad.draw_circle(c, r, Color(1, 1, 1, 0.38) if on else Color(0, 0, 0, 0.32))
		pad.draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.8), 3.0)
		_text(c, b[k][2], int(r * 0.42))
	if p.state in ["foot", "swim", "down"]:
		var o := joy_origin if "joy" in fingers.values() else Vector2(170, pad.size.y - 170)
		pad.draw_circle(o, 100, Color(0, 0, 0, 0.25))
		pad.draw_arc(o, 100, 0, TAU, 48, Color(1, 1, 1, 0.7), 3.0)
		pad.draw_circle(o + joy * 80, 42, Color(1, 1, 1, 0.6))
	if p.state == "swim":
		_text(Vector2(pad.size.x / 2, 40), "SWIMMING", 28, Color("8fe3ff"))
	if msg_time > 0:
		_text(Vector2(pad.size.x / 2, pad.size.y * 0.22), msg, 34, Color("ffe08a"))
	var hr: float = game.day.hour
	_text(Vector2(pad.size.x - 360, 100), "%02d:%02d" % [int(hr), int(fmod(hr, 1.0) * 60)], 22)
	_minimap(Vector2(pad.size.x - 200, 130), 100.0)

func _minimap(c: Vector2, r: float):
	var p: Vector3 = game.player.global_position
	var sc := r / 140.0
	var yaw: float = game.cam_yaw
	# screen up = camera forward
	var to := func(w: Vector3) -> Vector2:
		var d := Vector2(w.x - p.x, w.z - p.z)
		var f := Vector2(sin(yaw), cos(yaw))
		var rt := Vector2(-cos(yaw), sin(yaw))
		return c + Vector2(d.dot(rt), -d.dot(f)) * sc
	pad.draw_circle(c, r, Color("1d5f86"))
	var line := func(a: Vector3, b: Vector3, col: Color, width: float):
		var x: Vector2 = to.call(a)
		var y: Vector2 = to.call(b)
		var seg := Geometry2D.intersect_polyline_with_polygon([x, y], _circle(c, r))
		for s in seg:
			pad.draw_polyline(s, col, width)
	var land := PackedVector2Array()
	for v in [Vector3(-G.CITY, 0, -G.CITY), Vector3(G.CITY, 0, -G.CITY), Vector3(G.CITY, 0, G.CITY), Vector3(-G.CITY, 0, G.CITY)]:
		land.append(to.call(v))
	for poly in Geometry2D.intersect_polygons(land, _circle(c, r)):
		pad.draw_colored_polygon(poly, Color(0.35, 0.37, 0.4))
	for i in G.BLOCKS + 1:
		var u := G.road_coord(i)
		if absf(u - p.x) < 180:
			line.call(Vector3(u, 0, -G.HALF), Vector3(u, 0, G.HALF), Color(0.85, 0.85, 0.85), 4.0)
		if absf(u - p.z) < 180:
			line.call(Vector3(-G.HALF, 0, u), Vector3(G.HALF, 0, u), Color(0.85, 0.85, 0.85), 4.0)
	for car in game.cars:
		var q: Vector2 = to.call(car.global_position)
		if q.distance_to(c) < r - 4:
			pad.draw_circle(q, 3.5, Color("ffd23f"))
	var h: float = game.player.yaw
	var tip: Vector2 = to.call(p + Vector3(sin(h), 0, cos(h)) * 16)
	var l: Vector2 = to.call(p + Vector3(sin(h + 2.5), 0, cos(h + 2.5)) * 12)
	var rr: Vector2 = to.call(p + Vector3(sin(h - 2.5), 0, cos(h - 2.5)) * 12)
	pad.draw_colored_polygon(PackedVector2Array([tip, l, rr]), Color("3ef07a"))
	pad.draw_arc(c, r, 0, TAU, 48, Color.WHITE, 3.0)

var _circ := PackedVector2Array()
var _circ_at := Vector2.ZERO
func _circle(c: Vector2, r: float) -> PackedVector2Array:
	if _circ.is_empty() or _circ_at != c:
		_circ_at = c
		_circ = PackedVector2Array()
		for i in 32:
			_circ.append(c + Vector2.from_angle(TAU * i / 32.0) * r)
	return _circ
