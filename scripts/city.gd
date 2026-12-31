class_name City
extends Node3D
# procedural 2 x 2 km city, streamed in blocks around the player

const TALL := ["b_tower_blue", "b_tower_teal", "b_tower_step", "b_tower_dark", "b_round"]
const MID := ["b_apart_cream", "b_apart_pink", "b_apart_green", "b_apart_white"]
const LOW := ["b_shop_red", "b_shop_blue", "b_shop_green"]
# footprint x, z, collision height, far-silhouette colour
const SIZE := {
	"b_tower_blue": [20, 20, 93, "2f5f8a"], "b_tower_teal": [22, 18, 73, "1f6f6b"],
	"b_tower_step": [24, 24, 101, "8d7b68"], "b_tower_dark": [18, 22, 80, "2b2f3a"],
	"b_round": [20, 20, 82, "5aaad6"], "b_apart_cream": [22, 16, 29, "e9d8a6"],
	"b_apart_pink": [20, 18, 23, "d8978c"], "b_apart_green": [22, 18, 36, "9fbf9a"],
	"b_apart_white": [24, 16, 20, "e8e6e1"], "b_shop_red": [22, 16, 9, "e3c08d"],
	"b_shop_blue": [20, 18, 9, "b9cbd6"], "b_shop_green": [24, 16, 9, "d9b8a0"],
}
var view := 230.0
const CHUNK := 2
const TREE_DETAIL := 130.0
var lights_on := false
var water_material: ShaderMaterial
var loaded := {}
var queue := []
var last_key := Vector2i(999, 999)

func _ready():
	view = G.QUALITY[G.quality].view
	_build_ground()
	_build_far()

# ---------------- global pieces ----------------
func _static_box(parent: Node, pos: Vector3, size: Vector3):
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	b.add_child(s)
	b.position = pos
	parent.add_child(b)

func _plane(size: Vector2, y: float, mat: Material, sub := 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	p.subdivide_width = sub
	p.subdivide_depth = sub
	mi.mesh = p
	mi.material_override = mat
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _build_ground():
	_static_box(self, Vector3(0, -3.5, 0), Vector3(G.CITY * 2, 7, G.CITY * 2))
	_static_box(self, Vector3(0, -7, 0), Vector3(3000, 2, 3000))
	# far ground: paint the road grid so distant streets still read
	var gs := Shader.new()
	gs.code = """
shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 d = abs(mod(wp.xz + 1000.0 + 40.0, 80.0) - 40.0);
	float m = min(d.x, d.y);
	vec3 c = m < 5.5 ? vec3(0.07, 0.075, 0.09) : (m < 8.0 ? vec3(0.45, 0.42, 0.37) : vec3(0.3, 0.29, 0.26));
	ALBEDO = c;
	ROUGHNESS = 0.95;
}"""
	var gm := ShaderMaterial.new()
	gm.shader = gs
	_plane(Vector2(G.CITY * 2, G.CITY * 2), -0.06, gm, 24)
	# beach ramp ring down into the sea
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := G.CITY
	var b := G.CITY + 48.0
	var inner := [Vector3(-a, 0, -a), Vector3(a, 0, -a), Vector3(a, 0, a), Vector3(-a, 0, a)]
	var outer := [Vector3(-b, -6, -b), Vector3(b, -6, -b), Vector3(b, -6, b), Vector3(-b, -6, b)]
	for i in 4:
		var j := (i + 1) % 4
		for v in [inner[i], outer[i], outer[j], inner[i], outer[j], inner[j]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.79, 0.62, 0.29))
			st.add_vertex(v)
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = G.lib("sand_beach")
	mi.layers = 1 << (Reflector.HIDDEN_LAYER - 1)
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	# sea
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("ripples", G.tex("water_n"))
	water_material = wm
	# water is four strips so it never draws under the city
	var far := 2600.0
	var near := G.CITY + 8.0
	for r in [Rect2(-far, -far, far * 2, far - near), Rect2(-far, near, far * 2, far - near),
			Rect2(-far, -near, far - near, near * 2), Rect2(near, -near, far - near, near * 2)]:
		var w := _plane(r.size, G.WATER_Y, wm)
		w.layers = 1 << (Reflector.HIDDEN_LAYER - 1)
		w.position.x = r.position.x + r.size.x / 2
		w.position.z = r.position.y + r.size.y / 2
	# palms and boats along the shore
	var palms := []
	var boats := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for side in 4:
		var basis := Basis(Vector3.UP, side * PI / 2)
		var u := -a
		while u <= a:
			var off := rng.randf_range(2.0, 6.0)
			palms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), basis * Vector3(u, -off / 8.0, a + off)))
			u += rng.randf_range(14.0, 24.0)
		for k in 9:
			boats.append(Transform3D(basis * Basis(Vector3.UP, rng.randf() * TAU), basis * Vector3(rng.randf_range(-a, a), G.WATER_Y - 0.45, a + rng.randf_range(60, 130))))
	_multi(self, "p_palm", palms)
	_multi(self, "p_boat", boats)
	# invisible wall far out at sea
	for side in 4:
		var basis := Basis(Vector3.UP, side * PI / 2)
		var p: Vector3 = basis * Vector3(0, 0, 1200)
		_static_box(self, p, Vector3(2400, 20, 4) if side % 2 == 0 else Vector3(4, 20, 2400))

func _multi(parent: Node, mesh_name: String, list: Array, vis := 0.0) -> MultiMeshInstance3D:
	if list.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = G.mesh(mesh_name)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if vis > 0.0:
		mi.visibility_range_end = vis
	parent.add_child(mi)
	return mi

# ---------------- block layout (deterministic) ----------------
func block_center(i: int, j: int) -> Vector3:
	return Vector3(G.road_coord(i) + 40, 0, G.road_coord(j) + 40)

func block_buildings(i: int, j: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 1009 + j * 7919 + 11
	var c := block_center(i, j)
	var d := Vector2(c.x, c.z).length()
	if rng.randf() < 0.11 and not (i == 12 and j == 12):
		return []  # park
	var out := []
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var pool: Array
			var r := rng.randf()
			if d < 320:
				pool = TALL if r < 0.8 else MID
			elif d < 700:
				pool = MID if r < 0.6 else (TALL if r < 0.75 else LOW)
			else:
				pool = LOW if r < 0.65 else MID
			var n: String = pool[rng.randi() % pool.size()]
			var yaw := 0.0
			if rng.randf() < 0.5:
				yaw = 0.0 if sz > 0 else PI
			else:
				yaw = PI / 2 if sx > 0 else -PI / 2
			out.append([n, c + Vector3(sx * 17, 0, sz * 17), yaw])
	return out

func _build_far():
	var list := []
	for i in G.BLOCKS:
		for j in G.BLOCKS:
			list.append_array(block_buildings(i, j))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	# far silhouettes get painted windows so the skyline does not look like blocks
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
	float win = step(0.3, fract(wp.y / 3.4)) * step(0.25, fract(u / 3.2)) * step(abs(wn.y), 0.5);
	ALBEDO = mix(base, vec3(0.05, 0.12, 0.22), win * 0.8);
	ROUGHNESS = 0.85;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	box.material = mat
	mm.mesh = box
	mm.instance_count = list.size()
	for k in list.size():
		var e = list[k]
		var s = SIZE[e[0]]
		var h: float = s[2] * (0.5 if e[0] in ["b_tower_step", "b_tower_dark"] else 0.9)
		# a little smaller than the real model so it stays hidden inside it
		var t := Transform3D(Basis(Vector3.UP, e[2]).scaled_local(Vector3(s[0] * 0.66, h, s[1] * 0.66)), e[1] + Vector3(0, h / 2, 0))
		mm.set_instance_transform(k, t)
		mm.set_instance_color(k, Color(s[3]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------- streaming ----------------
func chunk_center(k: Vector2i) -> Vector3:
	return block_center(k.x * CHUNK, k.y * CHUNK) + Vector3(G.PITCH, 0, G.PITCH) * (CHUNK - 1) * 0.5

func update_around(p: Vector3):
	var key := Vector2i(int(floor((p.x + G.HALF) / 40.0)), int(floor((p.z + G.HALF) / 40.0)))
	if key == last_key:
		return
	last_key = key
	var want := {}
	var n := int(ceil(G.BLOCKS / float(CHUNK)))
	var reach := view + 40.0
	for i in n:
		for j in n:
			var c := chunk_center(Vector2i(i, j))
			var d := Vector2(c.x - p.x, c.z - p.z).length()
			if d < reach:
				want[Vector2i(i, j)] = d
	for k in loaded.keys():
		var c := chunk_center(k)
		if not want.has(k) and Vector2(c.x - p.x, c.z - p.z).length() > reach + 60:
			loaded[k].queue_free()
			loaded.erase(k)
	queue = want.keys().filter(func(k): return not loaded.has(k))
	queue.sort_custom(func(x, y): return want[x] < want[y])

func process_queue(count := 2):
	while count > 0 and not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		if not loaded.has(k):
			loaded[k] = _build_chunk(k)
			count -= 1

func _build_chunk(k: Vector2i) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var lists := {}
	var body := StaticBody3D.new()
	node.add_child(body)
	for di in CHUNK:
		for dj in CHUNK:
			var i := k.x * CHUNK + di
			var j := k.y * CHUNK + dj
			if i < G.BLOCKS and j < G.BLOCKS:
				_fill_block(i, j, lists, body)
	for n in lists:
		if n == "lamp_light":
			continue
		var mid := chunk_center(k)
		var local := []
		for t: Transform3D in lists[n]:
			local.append(Transform3D(t.basis, t.origin - mid))
		# position the batch at the chunk centre so distance based detail works
		var mi := _multi(node, n, local)
		mi.position = mid
		if n.begins_with("g_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n == "p_tree":
			mi.visibility_range_end = TREE_DETAIL
			var far := _multi(node, "p_tree_far", local)
			far.position = mid
			far.visibility_range_begin = TREE_DETAIL
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n in ["p_bench", "p_bush"]:
			mi.visibility_range_end = 170.0
	if lists.has("lamp_light"):
		var light := _multi(node, "p_lamp", lists["lamp_light"])
		light.multimesh.mesh = G.lamp_light_mesh()
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.layers = 1 << (Reflector.HIDDEN_LAYER - 1)
		light.add_to_group("night_only")
		light.visible = lights_on
	return node

func set_lights(on: bool):
	lights_on = on
	get_tree().call_group("night_only", "set_visible", on)

func _fill_block(i: int, j: int, lists: Dictionary, body: StaticBody3D):
	var add := func(n: String, pos: Vector3, yaw: float):
		if not lists.has(n):
			lists[n] = []
		lists[n].append(Transform3D(Basis(Vector3.UP, yaw), pos))
	var solid := func(pos: Vector3, size: Vector3, yaw: float):
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos + Vector3(0, size.y / 2, 0)
		cs.rotation.y = yaw
		body.add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 331 + j * 977 + 5
	var c := block_center(i, j)
	var x0 := G.road_coord(i)
	var z0 := G.road_coord(j)
	var xs := [x0]
	var zs := [z0]
	if i == G.BLOCKS - 1:
		xs.append(x0 + G.PITCH)
	if j == G.BLOCKS - 1:
		zs.append(z0 + G.PITCH)
	for x in xs:
		add.call("g_road", Vector3(x, 0, c.z), 0.0)
	for z in zs:
		add.call("g_road", Vector3(c.x, 0, z), PI / 2)
	for x in xs:
		for z in zs:
			add.call("g_cross", Vector3(x, 0, z), 0.0)
	var buildings := block_buildings(i, j)
	for e in buildings:
		add.call(e[0], e[1], e[2])
		var s = SIZE[e[0]]
		solid.call(e[1], Vector3(s[0], s[2], s[1]), e[2])
	# street furniture on all four sides: lamps, trees
	for side in 4:
		var basis := Basis(Vector3.UP, side * PI / 2)
		for u in [-22.0, 0.0, 22.0]:
			var p: Vector3 = c + basis * Vector3(u, 0, 33.2)
			add.call("p_lamp", p, side * PI / 2)
			add.call("lamp_light", p, side * PI / 2)
			solid.call(p, Vector3(0.25, 5, 0.25), 0.0)
		for u in [-29.0, -11.0, 11.0, 29.0]:
			if rng.randf() < 0.75:
				var p: Vector3 = c + basis * Vector3(u, 0, 30.6)
				add.call("p_tree" if rng.randf() < 0.7 else "p_pine", p, rng.randf() * TAU)
				solid.call(p, Vector3(0.5, 3, 0.5), 0.0)
		if rng.randf() < 0.4:
			add.call("p_bench", c + basis * Vector3(rng.randf_range(-18, 18), 0, 30.5), side * PI / 2 + PI)
	if buildings.is_empty():
		add.call("g_park", c, 0.0)
		solid.call(c, Vector3(11, 0.7, 11), 0.0)
		for k in 34:
			var q := Vector3(rng.randf_range(-27, 27), 0, rng.randf_range(-27, 27))
			if absf(q.x) < 8 or absf(q.z) < 5:
				continue
			var n: String = ["p_tree", "p_tree", "p_pine", "p_bush", "p_palm"][rng.randi() % 5]
			add.call(n, c + q, rng.randf() * TAU)
			if n != "p_bush":
				solid.call(c + q, Vector3(0.5, 3, 0.5), 0.0)
	else:
		add.call("g_block", c, 0.0)
