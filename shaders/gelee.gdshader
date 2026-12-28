shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec4 couleur : source_color = vec4(0.22, 0.78, 0.36, 1.0);
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
void vertex() {
	VERTEX += NORMAL * sin(TIME * 3.0 + VERTEX.y * 14.0 + VERTEX.x * 9.0) * 0.008;
}
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = couleur.rgb;
	EMISSION = couleur.rgb * (0.05 + f * 0.35) + vec3(flash);
	ALPHA = mix(0.52, 0.94, f);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
