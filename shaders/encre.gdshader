shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Trait à l'encre plein écran : profondeur + normales. Ne lit pas l'image, donc rien n'est recopié ni flouté.
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D norm : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 encre : source_color = vec3(0.15, 0.09, 0.08);
uniform float largeur = 1.25;
uniform float loin = 26.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

// Projection perspective centrée : la distance ne dépend que de deux termes de la matrice inverse.
float dist(vec2 uv, vec2 k) {
	return 1.0 / (textureLod(prof, uv, 0.0).r * k.x + k.y);
}
vec3 nrm(vec2 uv) {
	return normalize(textureLod(norm, uv, 0.0).xyz * 2.0 - 1.0);
}

void fragment() {
	// Main levée : la ligne tremble d'un demi-pixel et change d'épaisseur.
	vec2 px = VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV + px * 0.7 * vec2(sin(SCREEN_UV.y * 190.0), cos(SCREEN_UV.x * 210.0));
	float ep = largeur * (0.85 + 0.35 * sin(SCREEN_UV.x * 37.0 + SCREEN_UV.y * 29.0));
	vec2 o = px * ep;
	vec2 k = vec2(INV_PROJECTION_MATRIX[2].w, INV_PROJECTION_MATRIX[3].w);
	float c = dist(uv, k);
	float l = dist(uv - vec2(o.x, 0.0), k);
	float r = dist(uv + vec2(o.x, 0.0), k);
	float t = dist(uv - vec2(0.0, o.y), k);
	float b = dist(uv + vec2(0.0, o.y), k);
	// Perspective atmosphérique : l'encre pâlit avec la distance. Au-delà, inutile de chercher un trait.
	float pres = 1.0 - smoothstep(loin * 0.25, loin, min(c, min(l, r)));
	if (pres <= 0.0) discard;
	// Dérivée seconde : un sol vu de biais ne se couvre pas de traits.
	float ed = max(abs(l + r - 2.0 * c), abs(t + b - 2.0 * c)) / c;
	float ligne = smoothstep(0.035, 0.07, ed);
	float en = max(1.0 - dot(nrm(uv - vec2(o.x, 0.0)), nrm(uv + vec2(o.x, 0.0))), 1.0 - dot(nrm(uv - vec2(0.0, o.y)), nrm(uv + vec2(0.0, o.y))));
	ligne = max(ligne, smoothstep(0.30, 0.55, en) * 0.85);
	// L'essentiel de l'écran n'a pas de trait : on évite d'y mélanger un pixel transparent.
	if (ligne <= 0.0) discard;
	ALBEDO = encre;
	ALPHA = ligne * pres * 0.92;
}
