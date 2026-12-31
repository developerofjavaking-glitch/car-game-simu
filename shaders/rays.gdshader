// volumetric sun shafts: smear bright sky away from the sun
shader_type canvas_item;
render_mode blend_add;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 sun_uv = vec2(0.5);
uniform float strength = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.65, 0.35);
void fragment() {
	vec2 step_uv = (sun_uv - SCREEN_UV) / 22.0;
	vec2 uv = SCREEN_UV;
	float acc = 0.0;
	float decay = 1.0;
	for (int i = 0; i < 22; i++) {
		uv += step_uv;
		vec3 s = textureLod(screen_tex, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
		float lum = dot(s, vec3(0.3, 0.55, 0.15));
		acc += smoothstep(0.55, 0.95, lum) * decay * smoothstep(0.55, 0.0, distance(uv * vec2(1.7, 1.0), sun_uv * vec2(1.7, 1.0)));
		decay *= 0.93;
	}
	COLOR = vec4(tint * acc / 13.0 * strength, 1.0);
}
