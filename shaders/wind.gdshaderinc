// Viento: balanceo de la vegetación en el shader (sin coste en CPU). Lo comparten el
// material toon y su contorno para que el contorno no se despegue.
// `sway`: metros de desplazamiento por metro de altura sobre `sway_floor` (altura en el
// mundo; el suelo está en y = 0); 0 = quieta. Por altura del mundo y no de la pieza: las
// copas apiladas de un pino se mecen juntas, más arriba que abajo. La fase sale de la posición en el mundo de cada
// instancia (MultiMesh): cada mata y cada árbol se mueve a su ritmo.
uniform float sway = 0.0;
uniform float sway_floor = 0.0;

// Empuje (v0.68.0): la hierba se aparta del héroe. xyz = su posición; w = radio (0 = nada).
// Lo pone ToonMaterials.set_push cada fotograma en los materiales de hierba.
uniform vec4 push = vec4(0.0);

const vec3 WIND_DIRECTION = vec3(0.928, 0.0, 0.371);

vec3 wind_offset(vec3 local_vertex, mat4 model, float time) {
	mat3 basis = mat3(model);
	vec3 origin = model[3].xyz;
	float height = max(origin.y + (basis * local_vertex).y - sway_floor, 0.0);
	float phase = dot(origin.xz, vec2(0.37, 0.23));
	float gust = 0.55 + 0.45 * sin(time * 0.35 + origin.x * 0.05);
	float wave = 0.35 + sin(time * 1.7 + phase) * 0.5 + sin(time * 2.9 + phase * 1.9) * 0.18;
	vec3 world_offset = WIND_DIRECTION * (wave * gust * sway * height);
	if (push.w > 0.0) {
		vec2 away = origin.xz - push.xz;
		float distance_xz = length(away);
		float k = 1.0 - smoothstep(push.w * 0.3, push.w, distance_xz);
		vec2 direction = distance_xz > 0.001 ? away / distance_xz : vec2(1.0, 0.0);
		// Se tumba hacia fuera y baja un poco: más la punta que el pie.
		world_offset.xz += direction * k * height * 1.5;
		world_offset.y -= k * height * 0.4;
	}
	// Del mundo al espacio local de la pieza (las instancias llevan giro y escala).
	return inverse(basis) * world_offset;
}
