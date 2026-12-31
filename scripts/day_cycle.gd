class_name DayCycle
extends Node3D
# sun, sky, fog and the global "night" value; the evening sunset is the showpiece

const SECONDS_PER_HOUR := 45.0
# hour: sky top, horizon, sun colour, sun energy, ambient colour, ambient energy, night, glow
const KEYS := [
	[0.0, "04081a", "101a35", "8fa8ff", 0.16, "4a5a8c", 0.55, 1.0, 0.0],
	[5.0, "0a1230", "2a2f55", "8fa8ff", 0.14, "4a5a8c", 0.55, 1.0, 0.0],
	[6.4, "3a5a9a", "ff9a6a", "ffb27a", 0.55, "8a86a8", 0.65, 0.4, 0.8],
	[9.0, "3f7fd1", "bfd9ee", "fff2dc", 0.8, "b9cbe0", 0.78, 0.0, 0.0],
	[15.5, "3f7fd1", "c4d8ea", "fff0d4", 0.8, "b9cbe0", 0.76, 0.0, 0.1],
	[17.3, "3d67ad", "ffc27d", "ffc477", 0.85, "bda9b4", 0.7, 0.1, 0.7],
	[18.1, "2c3f7e", "ff7a3c", "ff8a42", 0.75, "a8809a", 0.68, 0.45, 1.0],
	[18.9, "151d48", "b9486a", "ff6a55", 0.3, "6c5f8e", 0.62, 0.8, 0.6],
	[20.0, "060b22", "1b2346", "8fa8ff", 0.16, "4a5a8c", 0.55, 1.0, 0.0],
	[24.0, "04081a", "101a35", "8fa8ff", 0.16, "4a5a8c", 0.55, 1.0, 0.0],
]
var hour := 17.2
var running := true
var night := 0.0
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var sun_dir := Vector3.UP
var glow_amount := 0.0
var sun_color := Color.WHITE
var _sky_timer := 0.0

func _ready():
	var q: Dictionary = G.QUALITY[G.quality]
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("clouds", G.tex("noise"))
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 160
	env.fog_depth_end = 1200
	env.fog_sky_affect = 0.0
	if q.glow:
		env.glow_enabled = true
		env.glow_intensity = 0.7
		env.glow_strength = 1.0
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 0.95
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = q.shadows
	if G.quality >= 2:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 110
		sun.directional_shadow_split_1 = 0.2
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 60
	sun.shadow_opacity = 0.6
	sun.shadow_blur = 1.2
	add_child(sun)
	RenderingServer.global_shader_parameter_set("ssr_steps", float(q.ssr))
	apply(true)

func set_hour(h: float):
	hour = fposmod(h, 24.0)
	apply(true)

# HUD button: day -> sunset -> night
func next_preset() -> String:
	if hour >= 9.0 and hour < 17.0:
		set_hour(17.9)
		return "SUNSET"
	elif hour >= 17.0 and hour < 19.5:
		set_hour(21.0)
		return "NIGHT"
	set_hour(12.0)
	return "DAY"

func _process(dt: float):
	if running:
		hour = fposmod(hour + dt / SECONDS_PER_HOUR, 24.0)
	_sky_timer -= dt
	if _sky_timer <= 0:
		_sky_timer = 0.3
		apply()

func apply(_force := false):
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= KEYS[i][0] and hour <= KEYS[i + 1][0]:
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var u := clampf((hour - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var col := func(k: int) -> Color: return Color(a[k]).lerp(Color(b[k]), u)
	night = lerpf(a[7], b[7], u)
	glow_amount = lerpf(a[8], b[8], u)
	sun_color = col.call(3)
	# the sun sets down the north-south streets (+Z); the moon sits high after dusk
	var day_t := clampf((hour - 6.0) / 12.6, 0.0, 1.0)
	var elev := sin(day_t * PI) * 62.0 + 4.0
	var azim := lerpf(160.0, 4.0, day_t)
	if hour > 19.3 or hour < 5.5:
		elev = 48.0
		azim = 35.0
	var e := deg_to_rad(elev)
	var z := deg_to_rad(azim)
	sun_dir = Vector3(sin(z) * cos(e), sin(e), cos(z) * cos(e))
	sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP)
	sun.light_color = sun_color
	sun.light_energy = lerpf(a[4], b[4], u)
	env.ambient_light_color = col.call(5)
	env.ambient_light_energy = lerpf(a[6], b[6], u)
	env.fog_light_color = col.call(2)
	sky_mat.set_shader_parameter("top", col.call(1))
	sky_mat.set_shader_parameter("horizon", col.call(2))
	sky_mat.set_shader_parameter("sun_color", sun_color)
	sky_mat.set_shader_parameter("night", night)
	sky_mat.set_shader_parameter("glow", glow_amount)
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	RenderingServer.global_shader_parameter_set("night", night)
