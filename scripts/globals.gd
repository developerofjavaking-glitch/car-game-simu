extends Node
# shared settings, asset cache and sounds

const PITCH := 80.0
const BLOCKS := 25
const HALF := 1000.0          # first road centre line
const CITY := 1008.0          # edge of city ground
const WATER_Y := -1.0

var character := "char_male"
var quality := 1
const QUALITY := [
	{"view": 160.0, "cars": 8, "peds": 9, "shadows": false, "ssr": 0, "planar": false, "glow": false, "rays": false, "birds": 18, "fish": 14},
	{"view": 190.0, "cars": 11, "peds": 14, "shadows": true, "ssr": 11, "planar": true, "glow": true, "rays": true, "birds": 34, "fish": 26},
	{"view": 270.0, "cars": 16, "peds": 20, "shadows": true, "ssr": 16, "planar": true, "glow": true, "rays": true, "birds": 50, "fish": 36},
]
const CAR_TYPES := {
	# top speed and acceleration of the player's car, in m/s (18 m/s = 65 km/h)
	"v_sedan": {"max": 18.0, "acc": 6.5}, "v_hatch": {"max": 17.0, "acc": 6.5},
	"v_suv": {"max": 17.0, "acc": 6.0}, "v_taxi": {"max": 17.0, "acc": 6.5},
	"v_pickup": {"max": 15.0, "acc": 5.5}, "v_sport": {"max": 23.0, "acc": 8.5},
	"v_cng": {"max": 11.0, "acc": 4.5},
}
var vehicle_meta := {}
var _scenes := {}
var _meshes := {}
var _mats := {}
var _sounds := {}

func _ready():
	var f := FileAccess.open("res://assets/vehicles.json", FileAccess.READ)
	vehicle_meta = JSON.parse_string(f.get_as_text())
	_make_sounds()

func scene(n: String) -> PackedScene:
	if not _scenes.has(n):
		_scenes[n] = load("res://assets/%s.glb" % n)
		var inst = _scenes[n].instantiate()
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			dress(mi.mesh)
		inst.free()
	return _scenes[n]

func mesh(n: String) -> Mesh:
	if not _meshes.has(n):
		var inst = scene(n).instantiate()
		var m: Mesh = inst.find_children("*", "MeshInstance3D", true, false)[0].mesh
		inst.free()
		if n == "p_lamp":
			_meshes["lamp_light"] = _subset(m, true)
			m = _subset(m, false)
		_meshes[n] = m
	return _meshes[n]

func lamp_light_mesh() -> Mesh:
	mesh("p_lamp")
	return _meshes["lamp_light"]

func _subset(src: Mesh, light: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var m := src.surface_get_material(s)
		if (m == _lib["beam"] or m == _lib["pool"]) == light:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
			out.surface_set_material(out.get_surface_count() - 1, m)
	return out

# ---------------- material library (PBR, emissive, light shafts) ----------------
var _lib := {}
var _tinted := {}

func _shader(file: String, params := {}, priority := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	for k in params:
		m.set_shader_parameter(k, params[k])
	m.render_priority = priority
	return m

func tex(n: String) -> Texture2D:
	return load("res://assets/tex/%s.png" % n)

func _std(col: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func surface(kind: String, scale: float, rough: float, bump := 0.8) -> ShaderMaterial:
	return _shader("surface", {"detail": tex(kind + "_d"), "bumps": tex(kind + "_n"), "scale": scale, "roughness": rough, "bump": bump})

func _build_library():
	_lib = {
		"vc": surface("concrete", 0.22, 0.82, 0.5),
		"road": surface("asphalt", 0.3, 0.72, 0.9),
		"walk": surface("paving", 0.4, 0.82, 0.8),
		"grass": surface("sand", 0.28, 0.95, 1.2),
		"sand_beach": surface("sand", 0.18, 0.95, 0.9),
		"window": _shader("window"),
		"litwindow": _shader("window", {"lit": 1.0}),
		"glow": _shader("glow"),
		"leaf": _shader("leaf"),
		"beam": _shader("beam", {}, 2),
		"pool": _shader("pool", {}, 2),
		"puddle": _shader("puddle", {"ripples": tex("water_n")}, 1),
		"headlight": _shader("glow", {"color": Color("fff3d0"), "day_power": 0.15, "night_power": 3.0}),
		"taillight": _shader("glow", {"color": Color("d8160e"), "day_power": 0.15, "night_power": 1.8}),
		"indicator": _shader("glow", {"color": Color("ff9d12"), "day_power": 0.1, "night_power": 1.0}),
		"sign": _shader("glow", {"color": Color("fff0a8"), "day_power": 0.05, "night_power": 1.3}),
		"chrome": _std(Color("dfe3ea"), 0.16, 1.0),
		"rim": _std(Color("b9bfc9"), 0.28, 0.9),
		"disc": _std(Color("6a6e76"), 0.4, 0.8),
		"tire": _std(Color("141416"), 0.92),
		"plastic": _std(Color("17191d"), 0.55),
		"accent": _std(Color("202226"), 0.35, 0.3),
		"interior": _std(Color("3a332f"), 0.8),
		"plate": _std(Color("eeeee8"), 0.45),
		"cngpaint": _std(Color("187f47"), 0.28, 0.35),
		"canopy": _std(Color("f2cf2e"), 0.5),
	}
	var glass := _std(Color(0.45, 0.68, 0.82, 0.26), 0.04, 0.6)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lib["glass"] = glass

func dress(m: Mesh):
	if _lib.is_empty():
		_build_library()
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		if mat and _lib.has(mat.resource_name):
			m.surface_set_material(i, _lib[mat.resource_name])

func lib(n: String) -> Material:
	if _lib.is_empty():
		_build_library()
	return _lib[n]

# tinted copy for one material slot (clothes, skin, car paint)
func tinted(slot: String, c: Color) -> StandardMaterial3D:
	var key := slot + c.to_html()
	if not _tinted.has(key):
		var m := _std(c, 0.85)
		match slot:
			"paint":
				m.roughness = 0.2
				m.metallic = 0.55
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"skin":
				m.roughness = 0.55
				m.rim_enabled = true
				m.rim = 0.25
			"hair":
				m.roughness = 0.42
		_tinted[key] = m
	return _tinted[key]

# ---------------- one draw call per model ----------------
# name: roughness, metallic, day emission, night emission, fixed colour (or null)
const SLOTS := {
	"paint": [0.2, 0.5, 0.0, 0.0, null], "chrome": [0.16, 1.0, 0.0, 0.0, "dfe3ea"], "rim": [0.28, 0.9, 0.0, 0.0, "b9bfc9"],
	"disc": [0.4, 0.8, 0.0, 0.0, "6a6e76"], "tire": [0.92, 0.0, 0.0, 0.0, "141416"], "plastic": [0.55, 0.0, 0.0, 0.0, "17191d"],
	"accent": [0.35, 0.3, 0.0, 0.0, "202226"], "interior": [0.8, 0.0, 0.0, 0.0, "3a332f"], "plate": [0.45, 0.0, 0.0, 0.0, "eeeee8"],
	"cngpaint": [0.28, 0.35, 0.0, 0.0, "187f47"], "canopy": [0.5, 0.0, 0.0, 0.0, "f2cf2e"],
	"headlight": [0.15, 0.0, 0.15, 3.0, "fff3d0"], "taillight": [0.15, 0.0, 0.15, 1.8, "d8160e"],
	"indicator": [0.2, 0.0, 0.1, 1.0, "ff9d12"], "sign": [0.3, 0.0, 0.05, 1.3, "fff0a8"],
	"skin": [0.55, 0.0, 0.03, 0.03, null], "shirt": [0.85, 0.0, 0.0, 0.0, null], "pants": [0.85, 0.0, 0.0, 0.0, null],
	"hair": [0.7, 0.0, 0.0, 0.0, null], "shoes": [0.5, 0.0, 0.0, 0.0, null], "sole": [0.8, 0.0, 0.0, 0.0, null],
	"eyewhite": [0.2, 0.0, 0.0, 0.0, null], "iris": [0.15, 0.0, 0.0, 0.0, null], "lips": [0.4, 0.0, 0.0, 0.0, null],
	"trim": [0.6, 0.0, 0.0, 0.0, null], "metal": [0.3, 0.8, 0.0, 0.0, null],
}
var _merged := {}
var _combo: ShaderMaterial

func merged(src: Mesh, colors := {}) -> Mesh:
	var key := "%d|%s" % [src.get_instance_id(), str(colors)]
	if _merged.has(key):
		return _merged[key]
	if not _combo:
		_combo = _shader("combo")
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	var keep := []
	for s in src.get_surface_count():
		var m: Material = src.surface_get_material(s)
		var slot := m.resource_name if m else ""
		if slot.begins_with("paint"):
			slot = "paint"
		var arr := src.surface_get_arrays(s)
		if not SLOTS.has(slot):
			keep.append([arr, _lib.get(slot, m)])
			continue
		var d: Array = SLOTS[slot]
		var col: Color
		if colors.has(slot):
			col = colors[slot]
		elif d[4] != null:
			col = Color(d[4])
		else:
			col = m.albedo_color
		var base := v.size()
		var count: int = arr[Mesh.ARRAY_VERTEX].size()
		v.append_array(arr[Mesh.ARRAY_VERTEX])
		n.append_array(arr[Mesh.ARRAY_NORMAL])
		var lin := col.srgb_to_linear()
		for i in count:
			c.append(lin)
			uv.append(Vector2(d[2], d[3]))
			uv2.append(Vector2(d[0], d[1]))
		if arr[Mesh.ARRAY_BONES] != null:
			bones.append_array(arr[Mesh.ARRAY_BONES])
			weights.append_array(arr[Mesh.ARRAY_WEIGHTS])
		for i in arr[Mesh.ARRAY_INDEX]:
			idx.append(base + i)
	var out := ImporterMesh.new()
	if not v.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		if not bones.is_empty():
			a[Mesh.ARRAY_BONES] = bones
			a[Mesh.ARRAY_WEIGHTS] = weights
		a[Mesh.ARRAY_INDEX] = idx
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _combo)
	for k in keep:
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, k[0], [], {}, k[1])
	out.generate_lods(25.0, 60.0, [])
	_merged[key] = out.get_mesh()
	return _merged[key]

func flat_mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		_mats[c] = m
	return _mats[c]

# ground height outside the city: beach ramp, then sea bed
func ground_height(p: Vector3) -> float:
	var d := maxf(absf(p.x), absf(p.z))
	if d <= CITY:
		return 0.0
	return maxf(-6.0, -(d - CITY) / 8.0)

func road_coord(i: int) -> float:
	return -HALF + i * PITCH

func _wav(seconds: float, fn: Callable, loop := false) -> AudioStreamWAV:
	var rate := 22050
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v: float = clampf(fn.call(float(i) / rate), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s

func _make_sounds():
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_sounds["punch"] = _wav(0.14, func(t): return (sin(TAU * 110 * t) * 0.6 + rng.randf_range(-0.5, 0.5)) * exp(-t * 35))
	_sounds["boom"] = _wav(1.6, func(t): return (rng.randf_range(-1.0, 1.0) * 0.6 + sin(TAU * (70 - 25 * t) * t)) * exp(-t * 2.6))
	_sounds["splash"] = _wav(0.6, func(t): return rng.randf_range(-0.6, 0.6) * sin(PI * minf(t * 3.0, 1.0)) * exp(-t * 5))
	_sounds["door"] = _wav(0.18, func(t): return (rng.randf_range(-0.4, 0.4) + sin(TAU * 180 * t)) * exp(-t * 28) * 0.6)
	_sounds["crash"] = _wav(0.45, func(t): return rng.randf_range(-0.9, 0.9) * exp(-t * 9))
	_sounds["engine"] = _wav(0.5, func(t): return (fmod(t * 60.0, 1.0) - 0.5) * 0.35 + sin(TAU * 120 * t) * 0.15, true)

func sound(n: String) -> AudioStreamWAV:
	return _sounds[n]

func play(n: String, volume_db := 0.0):
	if volume_db < -40.0:
		return
	var p := AudioStreamPlayer.new()
	p.stream = _sounds[n]
	p.volume_db = volume_db
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
