// wet patches that mirror the city (screen space reflection)
shader_type spatial;
render_mode blend_mix, depth_draw_never;
global uniform float night;
global uniform float ssr_steps;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
#include "res://shaders/ssr.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = texture(ripples, wp.xz * 0.35 + TIME * 0.015).xyz * 2.0 - 1.0;
	vec3 wn = normalize(vec3(n.x * 0.12, 1.0, n.y * 0.12));
	vec3 vn = normalize(mat3(VIEW_MATRIX) * wn);
	NORMAL = vn;
	ALBEDO = vec3(0.015, 0.02, 0.03);
	ROUGHNESS = 0.05;
	float fres = 0.35 + 0.65 * pow(1.0 - clamp(dot(vn, normalize(VIEW)), 0.0, 1.0), 3.0);
	if (ssr_steps > 0.5) {
		vec4 r = trace_ssr(VERTEX, reflect(normalize(VERTEX), vn), PROJECTION_MATRIX, INV_PROJECTION_MATRIX, depth_tex, screen_tex, int(ssr_steps));
		EMISSION = r.rgb * r.a * fres;
	}
	ALPHA = 0.8;
}
