// screen space reflection: march the mirrored view ray through the depth buffer
vec4 trace_ssr(vec3 origin, vec3 dir, mat4 proj, mat4 inv_proj, sampler2D dmap, sampler2D smap, int steps) {
	float stride = 0.5;
	vec3 p = origin + dir * 0.3;
	for (int i = 0; i < steps; i++) {
		p += dir * stride;
		stride *= 1.3;
		vec4 clip = proj * vec4(p, 1.0);
		if (clip.w <= 0.0) break;
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
		float d = textureLod(dmap, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 v = inv_proj * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
		vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
		float z = v.z / v.w;
		if (z > p.z && z - p.z < stride * 1.8 + 0.4) {
			vec2 e = smoothstep(vec2(0.0), vec2(0.1), uv) * smoothstep(vec2(0.0), vec2(0.1), 1.0 - uv);
			return vec4(textureLod(smap, uv, 0.0).rgb, e.x * e.y);
		}
	}
	return vec4(0.0);
}
