extends Node3D

var hero: CharacterModel
var day: DayCycle
var birds: Flock
var mirror: Reflector
var cam: Camera3D
var t := 0.0
var char_buttons := {}
var quality_buttons := []

func _ready():
	day = DayCycle.new()
	add_child(day)
	day.running = false
	day.set_hour(17.85)
	# seaside stage with a slice of the city behind it, mirrored in a sheet of water
	_box(Vector3(0, -0.6, -24), Vector3(90, 1.2, 44), G.lib("walk"), Color("77716a"))
	_water()
	var places := [["b_tower_blue", -26, -34], ["b_apart_cream", 2, -38], ["b_tower_step", 30, -40], ["b_round", -48, -22], ["b_shop_red", 44, -16],
		["p_palm", -10, -8], ["p_palm", 11, -10], ["p_tree", -18, -12], ["p_tree", 20, -14], ["p_lamp", -7, -5], ["p_lamp", 7, -5], ["p_bench", -4, -7]]
	for p in places:
		var n = G.scene(p[0]).instantiate()
		add_child(n)
		n.position = Vector3(p[1], 0, p[2])
	birds = Flock.new()
	add_child(birds)
	birds.setup(false, 24)
	birds.relocate(Vector3(0, 16, -18))
	birds.radius = 22.0
	var car = G.scene("v_sport").instantiate()
	add_child(car)
	car.position = Vector3(3.4, 0, -2.2)
	car.rotation.y = -0.7
	cam = Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.position = Vector3(0.2, 1.55, 4.3)
	cam.look_at(Vector3(0.1, 1.15, 0))
	_show_hero()
	_ui()

func _box(pos: Vector3, size: Vector3, mat: Material, col: Color):
	var m := MeshInstance3D.new()
	var st := SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = size
	var arr := b.get_mesh_arrays()
	var cols := PackedColorArray()
	cols.resize(arr[Mesh.ARRAY_VERTEX].size())
	cols.fill(col.srgb_to_linear())
	arr[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	m.mesh = am
	m.position = pos
	add_child(m)

func _water():
	var w := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	w.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("ripples", G.tex("water_n"))
	wm.set_shader_parameter("waves", 0.25)
	wm.set_shader_parameter("body", 0.97)
	w.material_override = wm
	w.position.y = -0.12
	w.layers = 1 << (Reflector.HIDDEN_LAYER - 1)
	add_child(w)
	if G.QUALITY[G.quality].planar:
		mirror = Reflector.new()
		mirror.plane_y = -0.12
		mirror.scale_factor = 0.5
		add_child(mirror)
		wm.set_shader_parameter("reflection", mirror.get_texture())
		wm.set_shader_parameter("planar", 1.0)

func _show_hero():
	if hero:
		hero.queue_free()
	hero = CharacterModel.new()
	add_child(hero)
	hero.setup(G.character)

func _process(dt: float):
	t += dt
	if mirror:
		mirror.follow(cam, true)
	if hero:
		hero.rotation.y = sin(t * 0.6) * 0.45

func _button(text: String, parent: Node, size := Vector2(300, 74), font := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font)
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b

func _label(text: String, parent: Node, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	parent.add_child(l)
	return l

func _ui():
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(root)
	var left := VBoxContainer.new()
	left.position = Vector2(48, 36)
	left.add_theme_constant_override("separation", 14)
	root.add_child(left)
	_label("VELOCITY SIMULATOR", left, 56)
	_label("CHARACTER", left, 24)
	var row := HBoxContainer.new()
	left.add_child(row)
	for k in [["char_male", "BOY"], ["char_female", "GIRL"]]:
		var b := _button(k[1], row, Vector2(150, 70))
		char_buttons[k[0]] = b
		b.pressed.connect(func():
			G.character = k[0]
			_show_hero()
			_refresh())
	_label("GRAPHICS", left, 24)
	var row2 := HBoxContainer.new()
	left.add_child(row2)
	for i in 3:
		var b := _button(["LOW", "MEDIUM", "HIGH"][i], row2, Vector2(130, 60), 24)
		quality_buttons.append(b)
		b.pressed.connect(func():
			G.quality = i
			_refresh())
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	right.offset_left = -368
	right.offset_top = -200
	right.offset_right = -48
	right.offset_bottom = -40
	right.add_theme_constant_override("separation", 14)
	root.add_child(right)
	var start := _button("START", right, Vector2(320, 96), 44)
	start.pressed.connect(start_game)
	_button("QUIT", right, Vector2(320, 60), 24).pressed.connect(func(): get_tree().quit())
	_refresh()

func _refresh():
	for k in char_buttons:
		char_buttons[k].modulate = Color("7dffa8") if G.character == k else Color.WHITE
	for i in 3:
		quality_buttons[i].modulate = Color("7dffa8") if G.quality == i else Color.WHITE

func start_game():
	get_tree().change_scene_to_file("res://scenes/game.tscn")
