// foliage moving in the wind
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float amp = clamp(VERTEX.y - 1.0, 0.0, 5.0) * 0.018;
	VERTEX.x += sin(TIME * 1.6 + w.x * 0.4 + w.z * 0.3) * amp;
	VERTEX.z += cos(TIME * 1.3 + w.z * 0.5) * amp;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	BACKLIGHT = COLOR.rgb * 0.5;
}
