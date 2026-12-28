shader_type canvas_item;
// Fond des menus : le jeu passe flou et chaud derrière le carnet.
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float force : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE * 5.0 * force;
	float l = 2.6 * force;
	vec3 c = textureLod(ecran, SCREEN_UV, l).rgb * 0.36;
	c += textureLod(ecran, SCREEN_UV + vec2(p.x, p.y), l).rgb * 0.16;
	c += textureLod(ecran, SCREEN_UV + vec2(-p.x, p.y), l).rgb * 0.16;
	c += textureLod(ecran, SCREEN_UV + vec2(p.x, -p.y), l).rgb * 0.16;
	c += textureLod(ecran, SCREEN_UV + vec2(-p.x, -p.y), l).rgb * 0.16;
	float v = length((UV - 0.5) * vec2(1.25, 1.1));
	vec3 nuit = c * vec3(0.50, 0.40, 0.38) * (1.0 - 0.75 * smoothstep(0.35, 0.95, v));
	COLOR = vec4(mix(c, nuit, force), 1.0);
}
