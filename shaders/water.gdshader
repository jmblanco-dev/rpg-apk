// Agua de la región 1 (v0.50.3): estanque, canal y cascada con un solo material.
// Antes eran planos de un color sin movimiento. Todo se anima con TIME en la GPU
// (sin partículas nuevas ni CPU) y cada pieza dice qué es por instancia:
//   kind 0 = estanque: ondas que salen de `origin` y espuma en el borde (`radius`).
//   kind 1 = canal: corriente que avanza en la dirección `flow` (xz) con brillos.
//   kind 2 = cascada: hilos que caen y espuma abajo.
//   kind 3 = río (v0.52.0): ancho, con la corriente en `flow`. Desde la v0.62.1 es agua
//   dibujada: tres bandas de color planas y la red de espuma de una textura que baja con
//   el agua, más en las orillas. Cada tramo dice su centro (`origin`) y su medio ancho
//   (`radius`).
// `tint` es el color (gris con la Penumbra, azul al volver la vida); `tint.a` lo
// usa el vaciado del estanque para apagarla.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

instance uniform vec4 tint : source_color = vec4(0.45, 0.72, 0.95, 0.8);
instance uniform int kind = 0;
instance uniform vec3 origin = vec3(0.0);
instance uniform float radius = 3.6;
instance uniform vec2 flow = vec2(1.0, 0.0);
// Espuma del río (v0.62.1): rojo, red de celdas; verde, manchas (tools/textures).
uniform sampler2D foam_tex : hint_default_black, repeat_enable, filter_linear_mipmap;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Ruido de valor suave (dos octavas bastan: es agua vista desde arriba).
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.3 + vec2(5.2, 1.3)) * 0.35;
}

// Brillos que serpentean: dos senos cruzados, sólo las crestas.
float glints(vec2 p, float t) {
	float a = sin(p.x * 2.3 + sin(p.y * 1.7 + t * 0.9) * 1.4 + t * 1.3);
	float b = sin(p.y * 2.9 + sin(p.x * 1.3 - t * 0.7) * 1.2 - t * 1.1);
	return smoothstep(0.82, 0.98, a * 0.5 + b * 0.5);
}

void fragment() {
	vec3 color = tint.rgb;
	float light = 0.0;
	float alpha = tint.a;
	float t = TIME;
	if (kind == 0) {
		vec2 d = world.xz - origin.xz;
		float dist = length(d);
		float rings = smoothstep(0.86, 1.0, sin(dist * 3.4 - t * 2.6) * 0.5 + 0.5) * (1.0 - smoothstep(0.0, radius, dist)) * 0.7;
		float foam = smoothstep(radius - 0.55, radius - 0.1, dist);
		light = max(rings, glints(world.xz * 0.9, t) * 0.55);
		color = mix(color * 0.82, color, smoothstep(radius, 0.0, dist));
		color = mix(color, vec3(1.0), foam * 0.75);
		alpha = mix(alpha, min(1.0, alpha + 0.2), foam);
	} else if (kind == 1) {
		vec2 dir = normalize(flow);
		vec2 side = vec2(-dir.y, dir.x);
		vec2 p = vec2(dot(world.xz, side), dot(world.xz, dir));
		float streak = smoothstep(0.7, 0.95, sin(p.y * 3.0 - t * 4.0 + sin(p.x * 5.0) * 1.5) * 0.5 + 0.5);
		light = max(streak * 0.6, glints(p * vec2(2.0, 0.6) + vec2(0.0, -t * 1.6), t) * 0.5);
	} else if (kind == 3) {
		// v0.62.1: agua dibujada y barata. Antes había crestas y destellos claros alargados
		// con la corriente sobre un azul claro, y desde arriba parecía un rayo de luz.
		// Ahora: tres bandas de color planas (honda, media, orilla) con bordes ondulados y
		// la «red» de espuma de una textura que se repite (water_foam.png), en dos capas
		// que bajan a distinto ritmo; más espuma en las orillas, a trozos. Sin brillos.
		vec2 dir = normalize(flow);
		vec2 side = vec2(-dir.y, dir.x);
		vec2 p = vec2(dot(world.xz, side), dot(world.xz, dir));
		// 0 en el centro del cauce, 1 en la orilla.
		float edge = clamp(abs(dot(world.xz - origin.xz, side)) / max(radius, 0.1), 0.0, 1.0);
		float speed = mix(1.1, 0.5, edge);
		vec2 q1 = p * vec2(0.2, 0.14) - vec2(0.0, t * speed * 0.14);
		vec2 q2 = p * vec2(0.27, 0.2) + vec2(0.37, 0.11) - vec2(t * 0.02, t * speed * 0.2);
		vec4 a1 = texture(foam_tex, q1);
		vec4 a2 = texture(foam_tex, q2);
		// Bandas: el borde de cada una ondula con las manchas (verde de la textura).
		float wobble = (a1.g - 0.5) * 0.22;
		float band = edge + wobble;
		vec3 deep = tint.rgb * vec3(0.42, 0.56, 0.68);
		vec3 middle = tint.rgb * vec3(0.58, 0.72, 0.8);
		vec3 shore = mix(tint.rgb * vec3(0.72, 0.86, 0.86), vec3(0.42, 0.5, 0.42), 0.25);
		color = deep;
		color = mix(color, middle, step(0.38, band));
		color = mix(color, shore, step(0.74, band));
		// Espuma: la red de una capa, cortada por la otra para que salga a trozos; en
		// medio casi no hay, junto a la orilla mucha.
		float web = a1.r * (0.35 + a2.g * 0.9);
		float need = mix(0.89, 0.32, smoothstep(0.5, 0.98, edge));
		float foam = step(need, web);
		// Línea de orilla rota.
		foam = max(foam, step(0.93 - a2.g * 0.12, edge + (a2.r - 0.5) * 0.08));
		color = mix(color, vec3(0.86, 0.92, 0.94) * max(tint.b, 0.55) * 1.2, foam * 0.85);
		alpha = mix(0.9, 0.78, smoothstep(0.5, 1.0, edge));
		alpha = mix(alpha * tint.a / 0.8, 0.95, foam);
	} else {
		// Hilos verticales: cada columna cae a su ritmo; abajo, espuma.
		float column = floor(world.x * 7.0 + world.z * 7.0);
		float speed = 2.2 + hash(column) * 1.6;
		float threads = smoothstep(0.55, 0.9, fract(world.y * 0.55 + t * speed * 0.35 + hash(column + 3.0)));
		float foam = 1.0 - smoothstep(0.0, 0.9, world.y);
		light = threads * 0.55 + foam * 0.7;
		color = mix(color * 0.9, color, threads);
	}
	ALBEDO = mix(color, vec3(1.0), clamp(light, 0.0, 1.0) * 0.8);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
