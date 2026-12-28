shader_type spatial;
render_mode cull_back, diffuse_burley;
// Roche triplanaire. Deux textures par surface, tout est packé :
//   *_a : albedo (rgb) + hauteur (a)
//   *_n : normale xy, rugosité (b), émission (a)
// Les plans dont le poids est négligeable ne sont pas échantillonnés : ~2 plans en moyenne au lieu de 3.

uniform sampler2D mur_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D mur_n : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D sol_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D sol_n : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 glow : source_color = vec3(1.0);
uniform float glow_energy = 2.2;
uniform float tile_mur = 0.30;
uniform float tile_sol = 0.42;
uniform float bump = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 unpack(vec2 xy) {
	vec2 n = xy * 2.0 - 1.0;
	return vec3(n * bump, 1.0);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec4 a = vec4(0.0);
	vec4 m = vec4(0.0);
	vec3 nn = vec3(0.0);
	vec3 dx = dFdx(wpos);
	vec3 dy = dFdy(wpos);
	if (w.x > 0.02) {
		vec2 uv = wpos.zy * tile_mur;
		vec4 t = textureGrad(mur_n, uv, dx.zy * tile_mur, dy.zy * tile_mur);
		a += textureGrad(mur_a, uv, dx.zy * tile_mur, dy.zy * tile_mur) * w.x;
		m += t * w.x;
		vec3 k = unpack(t.xy);
		nn += vec3(0.0, k.y, k.x) * w.x;
	}
	if (w.z > 0.02) {
		vec2 uv = wpos.xy * tile_mur + 0.37;
		vec4 t = textureGrad(mur_n, uv, dx.xy * tile_mur, dy.xy * tile_mur);
		a += textureGrad(mur_a, uv, dx.xy * tile_mur, dy.xy * tile_mur) * w.z;
		m += t * w.z;
		vec3 k = unpack(t.xy);
		nn += vec3(k.x, k.y, 0.0) * w.z;
	}
	if (w.y > 0.02) {
		vec4 t;
		vec4 c;
		if (n.y > 0.0) {
			t = textureGrad(sol_n, wpos.xz * tile_sol, dx.xz * tile_sol, dy.xz * tile_sol);
			c = textureGrad(sol_a, wpos.xz * tile_sol, dx.xz * tile_sol, dy.xz * tile_sol);
		} else {
			t = textureGrad(mur_n, wpos.xz * tile_mur, dx.xz * tile_mur, dy.xz * tile_mur);
			c = textureGrad(mur_a, wpos.xz * tile_mur, dx.xz * tile_mur, dy.xz * tile_mur);
		}
		a += c * w.y;
		m += t * w.y;
		vec3 k = unpack(t.xy);
		nn += vec3(k.x, 0.0, k.y) * w.y;
	}
	// Grande variation peu coûteuse pour casser la répétition.
	float macro = 0.82 + 0.22 * sin(wpos.x * 0.31 + sin(wpos.z * 0.23) * 1.7) * sin(wpos.y * 0.37 + wpos.z * 0.19);
	float ao = COLOR.r;
	ALBEDO = a.rgb * macro * mix(0.55, 1.0, ao);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + nn), 0.0)).xyz);
	ROUGHNESS = clamp(m.b, 0.08, 1.0);
	SPECULAR = 0.4;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = glow * m.a * m.a * glow_energy;
}
