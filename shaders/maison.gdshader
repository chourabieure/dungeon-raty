shader_type spatial;
render_mode cull_back, unshaded;
// Décor de la forge : tout l'éclairage est baké dans Blender (Cycles). Zéro lampe dynamique sur les murs.
// Le feu du fourneau est une lightmap à part, modulée en direct : la pièce entière palpite pour le prix d'une multiplication.
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lm_jour : filter_linear, repeat_disable;
uniform sampler2D lm_feu : filter_linear, repeat_disable;
global uniform float forge_feu;
uniform float jour = 1.0;
uniform float expo = 1.0;
void fragment() {
	vec4 a = texture(tex_a, UV);
	vec4 n = texture(tex_n, UV);
	vec3 j = texture(lm_jour, UV2).rgb;
	vec3 f = texture(lm_feu, UV2).rgb;
	vec3 light = j * j * 4.0 * jour + f * f * 4.0 * forge_feu;
	// Relief : assombrit les creux selon la hauteur, le lustre accroche en lumière rasante.
	vec2 nn = n.xy * 2.0 - 1.0;
	float relief = 1.0 + (nn.y * 0.55 + nn.x * 0.30);
	float lustre = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * (1.0 - n.b) * 0.9;
	ALBEDO = a.rgb * light * relief * expo + light * lustre * 0.12;
}
