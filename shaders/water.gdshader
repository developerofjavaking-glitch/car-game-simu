// sea: planar reflection when available, screen space reflection otherwise
shader_type spatial;
render_mode cull_disabled;
global uniform float night;
global uniform float ssr_steps;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform float planar = 0.0;
uniform float waves = 1.0;
uniform float body = 0.86;
uniform vec3 deep : source_color = vec3(0.01, 0.13, 0.27);
uniform vec3 shallow : source_color = vec3(0.07, 0.42, 0.52);
#include "res://shaders/ssr.gdshaderinc"
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 a = texture(ripples, wp.xz * 0.055 + vec2(TIME * 0.018, TIME * 0.011)).xyz * 2.0 - 1.0;
	vec3 b = texture(ripples, wp.zx * 0.13 - vec2(TIME * 0.025, -TIME * 0.017)).xyz * 2.0 - 1.0;
	vec2 slope = (a.xy + b.xy) * 0.11 * waves;
	vec3 wn = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 vn = normalize(mat3(VIEW_MATRIX) * wn);
	NORMAL = FRONT_FACING ? vn : -vn;
	float facing = clamp(dot(vn, normalize(VIEW)), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - facing, 4.0);
	vec3 base = mix(deep, shallow, clamp(facing + slope.x, 0.0, 1.0)) * mix(1.0, 0.25, night);
	ROUGHNESS = 0.08;
	METALLIC = 0.1;
	vec4 r = vec4(0.0);
	if (planar > 0.5) {
		r = vec4(texture(reflection, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + slope * 0.025).rgb, 1.0);
	} else if (ssr_steps > 0.5) {
		r = trace_ssr(VERTEX, reflect(normalize(VERTEX), vn), PROJECTION_MATRIX, INV_PROJECTION_MATRIX, depth_tex, screen_tex, int(ssr_steps));
	}
	float mirror = r.a * clamp(fres * 1.4 + 0.08, 0.0, 0.9);
	ALBEDO = base * (1.0 - mirror);
	EMISSION = r.rgb * mirror;
	ALPHA = clamp(body + fres * 0.2, 0.0, 0.98);
}
