shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// Contour par coque inversée : épaisseur constante à l'écran, trait plus fin de loin.
uniform vec3 encre : source_color = vec3(0.13, 0.075, 0.07);
uniform float largeur = 2.6;
instance uniform float flash : hint_range(0.0, 1.0), instance_index(3) = 0.0;
void vertex() {
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 d = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	d /= max(length(d), 1e-4);
	// Trait vivant : l'épaisseur varie doucement le long de la forme.
	float vie = 0.75 + 0.45 * sin(VERTEX.x * 31.0 + VERTEX.y * 23.0 + VERTEX.z * 17.0);
	p.xy += d / VIEWPORT_SIZE * VIEWPORT_SIZE.y / 1080.0 * 2.0 * largeur * vie * p.w * clamp(6.0 / max(p.w, 0.01), 0.35, 1.0);
	p.z = mix(p.z, p.w, 0.75);
	POSITION = p;
}
void fragment() {
	ALBEDO = mix(encre, vec3(1.0), flash);
}
