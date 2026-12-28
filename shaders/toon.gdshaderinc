// Lumière en aplats, commune à tout le jeu. Chaque lampe est ramenée à 4 paliers francs, avec un bord à peine adouci.
// La couleur de la lampe est conservée, son intensité est plafonnée : jamais de zone brûlée, comme sur un celluloïd.
// Les 4 paliers sont calculés d'un coup dans un vec4 : cette fonction tourne pour chaque lampe de chaque pixel.
const vec4 SEUILS = vec4(0.05, 0.17, 0.48, 1.3);
const vec4 PALIERS = vec4(0.10, 0.17, 0.24, 0.22);

vec3 aplats(vec3 color, float amount) {
	float lum = max(dot(color, vec3(0.30, 0.55, 0.15)), 1e-4);
	return color * (dot(PALIERS, smoothstep(SEUILS * 0.86, SEUILS * 1.10, vec4(lum * amount))) / lum);
}
