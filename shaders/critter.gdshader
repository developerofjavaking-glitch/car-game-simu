// flapping wings (birds) or swinging tail (fish)
shader_type spatial;
render_mode cull_disabled;
uniform float fish = 0.0;
uniform vec3 color : source_color = vec3(0.9);
void vertex() {
	float t = TIME * 9.0 + float(INSTANCE_ID) * 1.7;
	if (fish > 0.5) VERTEX.x += sin(t) * max(0.0, -VERTEX.z) * 0.35;
	else VERTEX.y += sin(t) * abs(VERTEX.x) * 0.55;
}
void fragment() { ALBEDO = color; ROUGHNESS = 0.7; }
