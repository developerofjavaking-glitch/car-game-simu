// day, sunset and night sky with sun glow, clouds and stars
shader_type sky;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 sun_color : source_color;
uniform float night = 0.0;
uniform float glow = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(horizon, top, pow(h, 0.55));
	float s = max(dot(EYEDIR, sun_dir), 0.0);
	c += sun_color * (pow(s, 6.0) * 0.55 * glow + pow(s, 80.0) * 0.5);
	c += sun_color * smoothstep(0.9985, 0.9993, s) * 3.0 * (1.0 - night);
	if (EYEDIR.y > 0.02) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.18) * 0.22 + TIME * 0.0015;
		float n = texture(clouds, uv).r * 0.7 + texture(clouds, uv * 2.7).r * 0.3;
		float cl = smoothstep(0.52, 0.78, n) * smoothstep(0.02, 0.2, EYEDIR.y);
		vec3 cc = mix(mix(vec3(1.0), sun_color, glow), horizon, 0.25) * (1.0 - night * 0.85);
		c = mix(c, cc, cl * 0.75);
		vec3 g = floor(EYEDIR * 220.0);
		float st = fract(sin(dot(g, vec3(12.9898, 78.233, 45.164))) * 43758.5453);
		c += vec3(step(0.9975, st)) * night * (1.0 - cl);
	}
	COLOR = c;
}
