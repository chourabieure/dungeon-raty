// Matériau commun à tous les kits Blender : un atlas, un matériau, des variations par instance.
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_orm : filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_e : source_color, filter_linear_mipmap, hint_default_black;
uniform float glow_energy = 1.6;
uniform float rim = 0.0;
// Teinte appliquée au métal uniquement (rgb), a = force.
instance uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// 0 = froid, 1 = blanc de chaud.
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;
// Reflet propre du métal, pour que les filons restent lisibles dans le noir.
instance uniform float sheen : hint_range(0.0, 1.0) = 0.0;
// Éclair blanc à l'impact.
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

vec3 blackbody(float t) {
	return vec3(smoothstep(0.05, 0.55, t), smoothstep(0.30, 0.95, t) * 0.75, smoothstep(0.75, 1.10, t) * 0.6);
}

void vertex() {
#ifdef VIEWMODEL
	// Écrase la profondeur vers la caméra : les mains ne traversent jamais les murs.
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	p.z = mix(p.z, p.w, 0.75);
	POSITION = p;
#endif
}

void fragment() {
	vec3 orm = texture(tex_orm, UV).rgb;
	vec3 a = texture(tex_a, UV).rgb;
	a = mix(a, a * tint.rgb * 1.25, tint.a * orm.b);
	ALBEDO = a;
	ROUGHNESS = orm.g;
	// Pas de réflexions dans une grotte : un métal pur serait noir. On garde la moitié en diffus.
	METALLIC = orm.b * 0.45;
	SPECULAR = mix(0.4, 0.9, orm.b);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL_MAP = texture(tex_n, UV).rgb;
	EMISSION = texture(tex_e, UV).rgb * glow_energy + a * orm.b * sheen + blackbody(heat) * heat * 3.0 * max(orm.b, 0.0) + vec3(1.0, 0.92, 0.8) * flash;
	RIM = rim;
	RIM_TINT = 0.4;
}
