// Marca del golpe (v1.0.1): un dibujo de frente a la cámara que dice con qué se ha pegado.
// Sustituye al aro que compartían todas las armas (CombatFX.weapon_impact). La forma va por
// material (`style`, CombatFX.Mark); color, avance y giro, por instancia.
//   0 = corte de espada, 1 = tajo pesado, 2 = dos cortes de daga, 3 = punta de flecha,
//   4 = runa de bastón.
// Todas llevan por fuera un filo de tinta, como el contorno del resto del juego.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform int style = 0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.6, 1.0);
instance uniform float progress = 0.0;
instance uniform float turn = 0.0;

const vec3 INK = vec3(0.014, 0.006, 0.014);
const float LINE = 0.05;

void vertex() {
	// Cartel: el cuadrado se abre en el plano de la pantalla, girado `turn`.
	vec2 corner = VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	corner = vec2(corner.x * cos(turn) - corner.y * sin(turn), corner.x * sin(turn) + corner.y * cos(turn));
	vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (center + vec4(corner, 0.0, 0.0));
}

// Hoja afilada por las dos puntas a lo largo de x: > 0 dentro. `from` la come por la cola.
float blade(vec2 p, float half_length, float half_width, float from) {
	float x = p.x / half_length;
	float taper = 1.0 - x * x;
	float eaten = smoothstep(from - 0.5, from + 0.5, x);
	// Fuera de las puntas y en la parte ya borrada baja de golpe: si no, la tinta seguía sola.
	return half_width * min(taper * eaten, taper) - (1.0 - eaten) * 0.2 - abs(p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float open = 1.0 - pow(1.0 - clamp(progress * 2.5, 0.0, 1.0), 3.0);
	float leave = smoothstep(0.35, 1.0, progress);
	float shape = -1.0;
	float hot = 0.0;
	if (style == 0) {
		// Un corte largo y limpio.
		shape = blade(p, 0.94 * open + 0.01, 0.15, leave * 2.6 - 1.6);
		hot = shape - 0.07;
	} else if (style == 1) {
		// Tajo curvo y ancho: una media luna (las chispas y el polvo los pone weapon_impact).
		vec2 q = vec2(p.x, p.y + 0.5 * p.x * p.x - 0.2);
		shape = blade(q, 0.92 * open + 0.01, 0.17, leave * 2.6 - 1.6);
		hot = shape - 0.085;
	} else if (style == 2) {
		// Dos cortes cortos y finos, casi paralelos; el segundo sale un instante después.
		float late = 1.0 - pow(1.0 - clamp((progress - 0.12) * 3.0, 0.0, 1.0), 3.0);
		vec2 q = vec2(p.x * 0.97 + p.y * 0.22, p.y * 0.97 - p.x * 0.22);
		shape = blade(q - vec2(0.0, 0.17), 0.72 * open + 0.01, 0.085, leave * 2.6 - 1.6);
		q = vec2(p.x * 0.97 - p.y * 0.22, p.y * 0.97 + p.x * 0.22);
		shape = max(shape, blade(q + vec2(0.0, 0.17), 0.72 * late + 0.01, 0.085, leave * 2.6 - 1.6));
		hot = shape - 0.035;
	} else if (style == 3) {
		// La flecha entra por -x: una aguja larga y dos barbas que se abren hacia atrás.
		shape = blade(p - vec2(-0.2, 0.0), 0.72 * open + 0.01, 0.08, leave * 2.6 - 1.6);
		vec2 q = vec2(p.x - 0.34, abs(p.y));
		q = vec2(-q.x * 0.75 + q.y * 0.66, q.x * 0.66 + q.y * 0.75) - vec2(0.3, 0.0);
		shape = max(shape, blade(q, 0.36 * open + 0.01, 0.08 * (1.0 - leave), -2.0));
		hot = shape - 0.035;
	} else {
		// Runa: un aro partido y, dentro, un rombo que gira al revés.
		float r = length(p);
		float angle = atan(p.y, p.x + 0.00001) / 6.28318 + 0.5;
		float size = 0.35 + 0.5 * open;
		float width = 0.085 * (1.0 - leave);
		float gap = abs(fract(angle * 3.0 + progress * 0.5) - 0.5);
		shape = min(width - abs(r - size), (0.42 - gap) * 1.2);
		float spin = -progress * 1.6;
		vec2 q = vec2(p.x * cos(spin) - p.y * sin(spin), p.x * sin(spin) + p.y * cos(spin));
		shape = max(shape, width * 0.8 - abs(abs(q.x) + abs(q.y) - size * 0.62));
		hot = shape - 0.045;
	}
	float body = smoothstep(0.0, 0.02, shape);
	float ink = smoothstep(-LINE, -LINE + 0.02, shape);
	vec3 color = mix(tint.rgb, vec3(1.0, 0.99, 0.94), smoothstep(-0.01, 0.02, hot));
	ALBEDO = mix(INK, color, body);
	ALPHA = clamp(ink * tint.a * (1.0 - smoothstep(0.75, 1.0, progress)), 0.0, 1.0);
}
