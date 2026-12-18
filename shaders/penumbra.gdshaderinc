// La Penumbra (docs/STORY.md §7): apaga el color del mundo y deja que vuelva en
// ondas desde varios focos. Con penumbra = 0 (por defecto) no hace nada.
uniform float penumbra = 0.0;
// Focos donde ha vuelto el color: xyz = centro, w = radio (0 o menos: foco sin usar).
// Hasta 4 a la vez (el claro usa uno; el bosque, uno por hoguera y el final).
uniform vec4 restore_spots[4];
// Fuerza de la franja dorada de cada foco (v0.73.0): 1 mientras la onda avanza y 0 cuando
// se para. Antes la franja se quedaba fija en el borde del color de cada higuera y se veía
// como manchas y líneas amarillas (blancas con el brillo) en partes del bosque.
uniform vec4 restore_fronts = vec4(0.0);

// Devuelve el color apagado según la distancia a los focos; añade el frente dorado a `glow`.
// `dim` (0..1) dice cuánto se ha apagado ese punto (lo usa el suelo para el contraste).
vec3 apply_penumbra_dim(vec3 color, vec3 world, inout vec3 glow, out float dim) {
	float each[4];
	float fronts[4];
	float restored = 0.0;
	for (int i = 0; i < 4; i++) {
		each[i] = 0.0;
		fronts[i] = 0.0;
		float radius = restore_spots[i].w;
		if (radius <= 0.0) {
			continue;
		}
		float dist = distance(world.xz, restore_spots[i].xz);
		each[i] = 1.0 - smoothstep(radius - 2.5, radius, dist);
		// Frente de la onda: una franja dorada que avanza.
		fronts[i] = smoothstep(radius - 1.4, radius - 0.2, dist) * (1.0 - smoothstep(radius - 0.2, radius + 0.5, dist)) * restore_fronts[i];
		restored = max(restored, each[i]);
	}
	// v0.64.0: el frente de un foco sólo brilla donde ningún otro foco ha devuelto ya el
	// color. Antes el borde de una higuera se veía dentro del color de otra como una
	// línea dorada recta y fija (el círculo es enorme) cruzando el bosque.
	float band = 0.0;
	for (int i = 0; i < 4; i++) {
		float others = 0.0;
		for (int j = 0; j < 4; j++) {
			if (j != i) {
				others = max(others, each[j]);
			}
		}
		band = max(band, fronts[i] * (1.0 - others));
	}
	dim = penumbra * (1.0 - restored);
	float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
	vec3 ash = vec3(lum) * vec3(0.72, 0.71, 0.76);
	// v0.63.1: más suave (0,9 → 0,5); se suma encima de todo lo que toca.
	glow += vec3(1.0, 0.78, 0.35) * band * penumbra * 0.5;
	return mix(color, ash, dim * 0.88);
}

vec3 apply_penumbra(vec3 color, vec3 world, inout vec3 glow) {
	float dim;
	return apply_penumbra_dim(color, world, glow, dim);
}
