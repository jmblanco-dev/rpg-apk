// Agua de la región 1 (v0.50.3): estanque, canal y cascada con un solo material.
// Antes eran planos de un color sin movimiento. Todo se anima con TIME en la GPU
// (sin partículas nuevas ni CPU) y cada pieza dice qué es por instancia:
//   kind 0 = estanque: ondas que salen de `origin` y espuma en el borde (`radius`).
//   kind 1 = canal: corriente que avanza en la dirección `flow` (xz) con brillos.
//   kind 2 = cascada: hilos que caen y espuma abajo.
//   kind 3 = río (v0.52.0): como el canal, pero ancho: corrientes largas y suaves.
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
		float lanes = sin(p.x * 1.1 + sin(p.y * 0.35) * 1.2);
		float streak = smoothstep(0.84, 0.97, sin(p.y * 0.9 - t * 2.2 + lanes * 2.0) * 0.5 + 0.5) * smoothstep(-0.2, 0.6, lanes);
		light = max(streak * 0.45, glints(p * vec2(0.9, 0.35) + vec2(0.0, -t * 1.2), t) * 0.4);
		color *= 0.9;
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
