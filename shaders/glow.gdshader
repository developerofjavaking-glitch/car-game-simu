// emissive lamps, signs and vehicle lights
shader_type spatial;
global uniform float night;
uniform vec3 color : source_color = vec3(1.0, 0.92, 0.65);
uniform float day_power = 0.1;
uniform float night_power = 2.2;
void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.2;
	EMISSION = color * mix(day_power, night_power, night);
}
