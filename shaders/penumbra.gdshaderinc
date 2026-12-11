// La Penumbra (docs/STORY.md §7): apaga el color del mundo y deja que vuelva en
// una onda desde `restore_center`. Con penumbra = 0 (por defecto) no hace nada.
uniform float penumbra = 0.0;
uniform vec3 restore_center = vec3(0.0);
// Distancia hasta la que ya ha vuelto el color (negativa: nada todavía).
uniform float restore_radius = -10.0;

// Devuelve el color apagado según la distancia; añade el frente dorado a `glow`.
vec3 apply_penumbra(vec3 color, vec3 world, inout vec3 glow) {
	float dist = distance(world.xz, restore_center.xz);
	float restored = 1.0 - smoothstep(restore_radius - 2.5, restore_radius, dist);
	float dim = penumbra * (1.0 - restored);
	float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
	vec3 ash = vec3(lum) * vec3(0.72, 0.71, 0.76);
	// Frente de la onda: una franja dorada que avanza.
	float band = smoothstep(restore_radius - 1.4, restore_radius - 0.2, dist) * (1.0 - smoothstep(restore_radius - 0.2, restore_radius + 0.5, dist));
	glow += vec3(1.0, 0.78, 0.35) * band * penumbra * step(0.0, restore_radius) * 0.9;
	return mix(color, ash, dim * 0.88);
}
