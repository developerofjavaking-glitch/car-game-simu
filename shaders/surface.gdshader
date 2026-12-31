// PBR ground and wall surfaces: vertex colour + detail albedo, normal and roughness, mapped in world space
shader_type spatial;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_enable;
uniform float scale = 0.25;
uniform float roughness = 0.85;
uniform float bump = 0.8;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 a = abs(wn);
	vec2 uv; vec3 t; vec3 b;
	if (a.y > 0.6) { uv = wp.xz; t = vec3(1,0,0); b = vec3(0,0,1); }
	else if (a.x > a.z) { uv = vec2(wp.z, -wp.y); t = vec3(0,0,1); b = vec3(0,-1,0); }
	else { uv = vec2(wp.x, -wp.y); t = vec3(1,0,0); b = vec3(0,-1,0); }
	uv *= scale;
	float d = texture(detail, uv).r;
	vec3 n = texture(bumps, uv).xyz * 2.0 - 1.0;
	vec3 world_n = normalize(wn * n.z + (t * n.x - b * n.y) * bump);
	NORMAL = normalize(mat3(VIEW_MATRIX) * (FRONT_FACING ? world_n : -world_n));
	ALBEDO = COLOR.rgb * (d * 2.0);
	ROUGHNESS = clamp(roughness + (0.5 - d) * 0.5, 0.05, 1.0);
	SPECULAR = 0.35;
}
