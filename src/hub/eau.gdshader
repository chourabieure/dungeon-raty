shader_type spatial;
render_mode depth_draw_opaque, diffuse_toon, specular_disabled;
// Lac dessiné : deux aplats et des rides à l'encre claire qui glissent, animées par paliers comme les flammes.

varying vec3 monde;

float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = floor(TIME * 8.0) / 8.0;
	vec2 p = monde.xz;
	float n = bruit(p * vec2(0.7, 1.6) + vec2(t * 0.12, t * 0.05)) + 0.5 * bruit(p * vec2(1.9, 4.1) - vec2(t * 0.2, 0.0));
	float large = fwidth(n) * 1.5;
	float ride = 1.0 - smoothstep(0.02, 0.03 + large, abs(fract(n * 3.0) - 0.5) * 0.33);
	// Au loin les rides se fondent : pas de scintillement.
	ride *= clamp(1.0 - large * 4.0, 0.0, 1.0);
	vec3 eau = mix(vec3(0.05, 0.13, 0.17), vec3(0.09, 0.22, 0.26), step(0.78, n));
	ALBEDO = mix(eau, vec3(0.45, 0.66, 0.66), ride * 0.55);
	EMISSION = ALBEDO * 0.22;
	ROUGHNESS = 1.0;
}
