// one surface per model: colour per vertex, roughness/metal in UV2, emission strength in UV
shader_type spatial;
render_mode cull_disabled;
global uniform float night;
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	SPECULAR = 0.5;
	EMISSION = COLOR.rgb * mix(UV.x, UV.y, night);
}
