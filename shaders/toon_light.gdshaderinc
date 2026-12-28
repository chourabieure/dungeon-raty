#include "res://shaders/toon.gdshaderinc"
void light() {
	float nl = dot(NORMAL, LIGHT);
	// Demi-lambert : les faces tournées gardent un peu de lumière, l'ombre propre reste nette.
	float k = smoothstep(-0.12, 0.55, nl);
	DIFFUSE_LIGHT += aplats(LIGHT_COLOR / PI, k * ATTENUATION);
	// Reflet graphique, seulement sur le métal et les surfaces lisses.
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 38.0) * ATTENUATION * (1.0 - ROUGHNESS);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.10, 0.14, s) * 0.35;
}
