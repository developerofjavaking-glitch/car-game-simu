// reflective glass; some rooms light up (emissive) after sunset
shader_type spatial;
global uniform float night;
uniform float lit = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.75, 0.3, night);
	METALLIC = 0.65;
	ROUGHNESS = 0.08;
	vec3 cell = floor(wp / vec3(3.1, 3.3, 3.1));
	float h = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float on = max(lit, step(0.86, h));
	vec3 warm = mix(vec3(1.0, 0.68, 0.3), vec3(0.75, 0.85, 1.0), step(0.93, h));
	EMISSION = warm * on * smoothstep(0.15, 0.8, night) * (0.8 + h * 0.6);
}
