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

// Ver a través (v0.96.0): lo que queda por encima de la cabeza del héroe y entre él y la
// cámara se trama alrededor de él para que no desaparezca bajo una copa o un tejado.
// xyz = su posición; w = radio en pantalla, en metros (0 = nada). Lo pone
// ToonMaterials.set_cutaway cada fotograma en los materiales del decorado alto.
uniform vec4 cutaway = vec4(0.0);

// Cuánto se abre en este fragmento (en espacio de vista): 1 junto al héroe, 0 fuera.
float cutaway_amount(vec3 view_vertex, mat4 view_matrix, mat4 inv_view_matrix) {
	float world_y = (inv_view_matrix * vec4(view_vertex, 1.0)).y;
	vec3 hero = (view_matrix * vec4(cutaway.xyz + vec3(0.0, 0.9, 0.0), 1.0)).xyz;
	if (world_y < cutaway.y + 1.15 || view_vertex.z < hero.z + 0.4) {
		return 0.0;
	}
	return 1.0 - smoothstep(cutaway.w * 0.45, cutaway.w, length(view_vertex.xy - hero.xy));
}

// Trama 4x4 (Bayer): el borde se ve a través sin transparencia ni ordenar nada; el centro,
// abierto del todo.
bool cut_away(float amount, vec2 frag_coord) {
	ivec2 cell = ivec2(mod(frag_coord, 4.0));
	int index = cell.x + cell.y * 4;
	const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return amount * 1.15 > (BAYER[index] + 0.5) / 16.0;
}

const vec3 WIND_DIRECTION = vec3(0.928, 0.0, 0.371);

#include "res://shaders/gust.gdshaderinc"

vec3 wind_offset(vec3 local_vertex, mat4 model, float time) {
	mat3 basis = mat3(model);
	vec3 origin = model[3].xyz;
	float height = max(origin.y + (basis * local_vertex).y - sway_floor, 0.0);
	float phase = dot(origin.xz, vec2(0.37, 0.23));
	float gust = 0.45 + 0.75 * wind_gust(origin.xz, time);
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
