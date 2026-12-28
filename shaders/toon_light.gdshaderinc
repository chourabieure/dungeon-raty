#include "res://shaders/toon.gdshaderinc"
// Définir MAT avant l'include quand ROUGHNESS vaut toujours 1 (roche, gelée) : le reflet y est nul, on ne le calcule pas.
void light() {
	// Demi-lambert : les faces tournées gardent un peu de lumière, l'ombre propre reste nette.
	float k = smoothstep(-0.12, 0.55, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += aplats(LIGHT_COLOR / PI, k);
#ifndef MAT
	// Reflet graphique, seulement sur le métal et les surfaces lisses.
	if (ROUGHNESS < 1.0) {
		float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 38.0) * ATTENUATION * (1.0 - ROUGHNESS);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.10, 0.14, s) * 0.35;
	}
#endif
}
