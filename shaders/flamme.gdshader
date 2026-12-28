shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Flamme dessinée : trois aplats et un cerne, sur un simple quad tourné vers la caméra.
uniform float graine = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	// Tourne autour de Y seulement : la flamme reste debout.
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 z = normalize(vec3(CAMERA_POSITION_WORLD.x - c.x, 0.0, CAMERA_POSITION_WORLD.z - c.z));
	vec3 x = cross(vec3(0.0, 1.0, 0.0), z);
	float s = length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(c + (x * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y) * s, 1.0);
}
void fragment() {
	// Animation "sur deux" : 12 images par seconde, comme un dessin animé.
	float t = floor(TIME * 12.0) / 12.0 + graine;
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	p.x += (bruit(vec2(p.y * 2.6 - t * 2.6, graine)) - 0.5) * 0.75 * p.y;
	float w = 0.62 * sqrt(clamp(p.y * 3.2, 0.0, 1.0)) * pow(1.0 - p.y, 0.72);
	float d = w * (0.72 + 0.5 * bruit(vec2(p.x * 3.0, p.y * 4.0 - t * 4.0))) - abs(p.x);
	if (d < 0.0) discard;
	vec3 c = vec3(0.42, 0.13, 0.09);
	c = mix(c, vec3(0.93, 0.42, 0.16), step(0.035, d));
	c = mix(c, vec3(1.0, 0.72, 0.30), step(0.17, d + 0.10 - p.y * 0.16));
	c = mix(c, vec3(1.0, 0.95, 0.72), step(0.33, d + 0.12 - p.y * 0.36));
	ALBEDO = pow(c, vec3(1.6)) * 1.1;
}
