// Agua de la región 1 (v0.50.3): estanque, canal y cascada con un solo material.
// Antes eran planos de un color sin movimiento. Todo se anima con TIME en la GPU
// (sin partículas nuevas ni CPU) y cada pieza dice qué es por instancia:
//   kind 0 = estanque: ondas que salen de `origin` y espuma en el borde (`radius`).
//   kind 1 = canal: corriente que avanza en la dirección `flow` (xz) con brillos.
//   kind 2 = cascada: hilos que caen y espuma abajo.
//   kind 3 = río (v0.52.0): como el canal, pero ancho: corrientes largas y suaves. Desde
//   la v0.61.0 tiene fondo (más oscuro en medio, claro y turquesa en las orillas), manchas
//   que bajan con la corriente, rizos alargados y espuma rota en las orillas. Cada tramo
//   dice su centro (`origin`) y su medio ancho (`radius`).
// `tint` es el color (gris con la Penumbra, azul al volver la vida); `tint.a` lo
// usa el vaciado del estanque para apagarla.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

instance uniform vec4 tint : source_color = vec4(0.45, 0.72, 0.95, 0.8);
instance uniform int kind = 0;
instance uniform vec3 origin = vec3(0.0);
instance uniform float radius = 3.6;
instance uniform vec2 flow = vec2(1.0, 0.0);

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
		vec2 dir = normalize(flow);
		vec2 side = vec2(-dir.y, dir.x);
		vec2 p = vec2(dot(world.xz, side), dot(world.xz, dir));
		// 0 en el centro del cauce, 1 en la orilla.
		float edge = clamp(abs(dot(world.xz - origin.xz, side)) / max(radius, 0.1), 0.0, 1.0);
		// Corriente: la de en medio va más deprisa que la de las orillas.
		float speed = mix(1.5, 0.6, edge);
		vec2 q = p - vec2(0.0, t * speed);
		float body = fbm(q * vec2(0.55, 0.22));
		// Fondo: hondo y oscuro en medio, claro y algo turquesa en la orilla.
		vec3 deep = tint.rgb * vec3(0.62, 0.74, 0.86);
		vec3 shallow = mix(tint.rgb, vec3(0.62, 0.86, 0.82) * max(tint.b, 0.4) * 1.25, 0.4);
		color = mix(deep, shallow, smoothstep(0.25, 0.92, edge));
		color *= 0.9 + body * 0.2;
		// Rizos alargados que bajan con el agua (finos, no franjas blancas).
		float ripple = vnoise(q * vec2(1.6, 0.35) + vec2(body * 2.0, 0.0));
		float crest = smoothstep(0.72, 0.8, ripple) * (1.0 - smoothstep(0.8, 0.9, ripple));
		// Destellos pequeños sueltos.
		float sparkle = smoothstep(0.86, 0.93, vnoise(q * vec2(2.4, 1.1) + vec2(t * 0.3, 0.0))) * 0.6;
		// Espuma rota en las orillas.
		float foam = smoothstep(0.78, 0.96, edge + (fbm(q * vec2(1.4, 0.7)) - 0.5) * 0.35);
		light = crest * 0.32 + sparkle * 0.35;
		color = mix(color, vec3(0.94, 0.97, 1.0), foam * 0.7);
		alpha = mix(alpha + 0.12, alpha - 0.05, smoothstep(0.3, 1.0, edge));
		alpha = mix(alpha, min(1.0, alpha + 0.25), foam);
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
