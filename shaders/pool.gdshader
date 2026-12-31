// light falling on the pavement under a lamp
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, fog_disabled;
global uniform float night;
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.4);
uniform vec2 centre = vec2(0.0, 1.5);
uniform float radius = 3.6;
varying vec2 local;
void vertex() { local = VERTEX.xz; }
void fragment() {
	float d = clamp(1.0 - length(local - centre) / radius, 0.0, 1.0);
	ALBEDO = color * d * d * 0.55 * smoothstep(0.25, 0.9, night);
}
