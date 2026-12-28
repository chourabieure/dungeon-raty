// Lumière en aplats, commune à tout le jeu. Chaque lampe est ramenée à 4 paliers francs, avec un bord à peine adouci.
// La couleur de la lampe est conservée, son intensité est plafonnée : jamais de zone brûlée, comme sur un celluloïd.
float palier(float v, float t) {
	return smoothstep(t * 0.86, t * 1.10, v);
}

vec3 aplats(vec3 color, float amount) {
	float lum = max(dot(color, vec3(0.30, 0.55, 0.15)), 1e-4);
	float v = lum * amount;
	float q = 0.10 * palier(v, 0.05) + 0.17 * palier(v, 0.17) + 0.24 * palier(v, 0.48) + 0.22 * palier(v, 1.3);
	return color / lum * q;
}
