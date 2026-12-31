class_name Flock
extends MultiMeshInstance3D
# boids: separation, alignment and cohesion (birds in the sky, fish in the sea)

var fish := false
var count := 40
var home := Vector3.ZERO
var radius := 40.0
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var _next := 0
var min_speed := 6.0
var max_speed := 11.0

func setup(is_fish: bool, n: int):
	fish = is_fish
	count = n
	if fish:
		radius = 14.0
		min_speed = 1.2
		max_speed = 3.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh()
	mm.instance_count = count
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1500, -10, -1500), Vector3(3000, 100, 3000))
	for i in count:
		pos.append(Vector3(randf_range(-8, 8), randf_range(-1, 1), randf_range(-8, 8)))
		vel.append(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * min_speed)

func relocate(to: Vector3):
	var d := to - home
	home = to
	for i in count:
		pos[i] += d

func _mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris: Array
	if fish:
		var nose := Vector3(0, 0, 0.22)
		var up := Vector3(0, 0.07, 0.02)
		var dn := Vector3(0, -0.07, 0.02)
		var tail := Vector3(0, 0, -0.16)
		tris = [nose, up, tail, nose, tail, dn, tail, Vector3(0, 0.07, -0.28), Vector3(0, -0.07, -0.28),
			nose, Vector3(0.04, 0, 0.02), tail, nose, tail, Vector3(-0.04, 0, 0.02)]
	else:
		var nose := Vector3(0, 0, 0.32)
		var tail := Vector3(0, 0, -0.3)
		tris = [nose, Vector3(0.1, 0.02, 0), tail, nose, tail, Vector3(-0.1, 0.02, 0),
			Vector3(0.06, 0, 0.12), Vector3(0.78, 0, -0.08), Vector3(0.06, 0, -0.08),
			Vector3(-0.06, 0, 0.12), Vector3(-0.06, 0, -0.08), Vector3(-0.78, 0, -0.08)]
	for v in tris:
		st.add_vertex(v)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, G._shader("critter", {"fish": 1.0 if fish else 0.0, "color": Color("e8a13a") if fish else Color("e9edf2")}))
	return m

func _process(dt: float):
	if not visible:
		return
	dt = minf(dt, 0.05)
	# steering for a third of the flock each frame keeps the cost low
	var slice := maxi(1, count / 3)
	for k in slice:
		var i := (_next + k) % count
		var sep := Vector3.ZERO
		var ali := Vector3.ZERO
		var coh := Vector3.ZERO
		var near := 0
		for j in count:
			if i == j:
				continue
			var d := pos[j] - pos[i]
			var l := d.length_squared()
			if l < (1.2 if fish else 9.0):
				sep -= d / maxf(l, 0.05)
			if l < (16.0 if fish else 90.0):
				ali += vel[j]
				coh += d
				near += 1
		var acc := sep * (1.5 if fish else 4.0)
		if near > 0:
			acc += (ali / near - vel[i]) * 0.9 + (coh / near) * 0.35
		var back := home - pos[i]
		if Vector2(back.x, back.z).length() > radius:
			acc += back * 0.18
		acc.y += back.y * (2.0 if fish else 0.5)
		var v := vel[i] + acc * dt * 3.0
		v.y *= 0.9
		vel[i] = v.normalized() * clampf(v.length(), min_speed, max_speed)
	_next = (_next + slice) % count
	for i in count:
		pos[i] += vel[i] * dt
		var f := vel[i].normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(f, Vector3.UP, true), pos[i]))
