shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Gelée dessinée : deux aplats, un liseré clair, un reflet en virgule. On devine le squelette dedans.
uniform vec4 couleur : source_color = vec4(0.62, 0.78, 0.48, 1.0);
instance uniform float flash : hint_range(0.0, 1.0), instance_index(3) = 0.0;
void vertex() {
	VERTEX += NORMAL * sin(TIME * 3.0 + VERTEX.y * 14.0 + VERTEX.x * 9.0) * 0.008;
}
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float bord = smoothstep(0.52, 0.56, f);
	float virgule = smoothstep(0.90, 0.915, dot(NORMAL, normalize(vec3(-0.45, 0.62, 0.64))));
	ALBEDO = mix(couleur.rgb, couleur.rgb * vec3(0.72, 0.78, 0.74), bord) + virgule * 0.5;
	EMISSION = ALBEDO * 0.10 + vec3(flash);
	ALPHA = max(mix(0.62, 0.95, bord), virgule);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
}
#define MAT
#include "res://shaders/toon_light.gdshaderinc"
