// volumetric light shaft: soft additive cone, visible from dusk
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled;
global uniform float night;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.45);
uniform float strength = 0.16;
uniform float top = 5.8;
uniform float length_axis = 0.0;
uniform float reach = 9.0;
varying float along;
void vertex() {
	along = length_axis > 0.5 ? clamp(1.0 - abs(VERTEX.z) / reach, 0.0, 1.0) : clamp(VERTEX.y / top, 0.0, 1.0);
}
void fragment() {
	float soft = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float near = smoothstep(0.5, 4.0, -VERTEX.z);
	ALBEDO = color * strength * soft * near * pow(along, 1.3) * smoothstep(0.25, 0.9, night);
}
