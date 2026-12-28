shader_type spatial;
render_mode cull_back, unshaded;
// Décor de la forge : tout l'éclairage est baké dans Blender (Cycles). Zéro lampe dynamique sur les murs.
// Le feu du fourneau est une lightmap à part, modulée en direct : la pièce entière palpite pour le prix d'une multiplication.
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lm_jour : filter_linear, repeat_disable;
uniform sampler2D lm_feu : filter_linear, repeat_disable;
global uniform float forge_feu;
uniform float jour = 1.0;
uniform float expo = 1.0;
vec3 lumiere(vec3 c) {
	float l = max(dot(c, vec3(0.30, 0.55, 0.15)), 1e-4);
	float q = 0.12 * smoothstep(0.018, 0.026, l) + 0.18 * smoothstep(0.055, 0.075, l) + 0.24 * smoothstep(0.15, 0.20, l) + 0.24 * smoothstep(0.42, 0.55, l);
	return mix(vec3(1.0), c / l, 0.65) * q;
}
void fragment() {
	vec4 a = texture(tex_a, UV);
	vec3 j = texture(lm_jour, UV2).rgb;
	vec3 f = texture(lm_feu, UV2).rgb;
	// Mêmes aplats que les lampes dynamiques, appliqués à la lumière bakée.
	vec3 light = vec3(0.34, 0.30, 0.36) + lumiere(j * j * 4.0 * jour) + lumiere(f * f * 4.0 * forge_feu);
	ALBEDO = a.rgb * min(light, vec3(1.12)) * expo;
}
