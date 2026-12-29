// Agua de todo el juego (v0.63.0): río, canal, estanque y cascada con un solo material
// (WaterFX.material()). Todo se anima con TIME en la GPU; nada lee la profundidad ni la
// imagen de la pantalla (en el renderizador Mobile eso obliga a copiarla cada fotograma).
// La «profundidad» sale de lo que ya se sabe: la distancia a la orilla.
//   kind 0 = estanque: hondo en medio, orilla con espuma en `radius` desde `origin`.
//   kind 1 = canal: estrecho y rápido en la dirección `flow` (xz).
//   kind 2 = cascada: una lámina curva (UV.x de lado a lado, UV.y de arriba abajo; `radius`
//   su alto) con láminas, hilos, bandas que bajan, labio de luz y espuma abajo.
//   kind 3 = río: una cinta que sigue la curva del cauce (v0.63.1). UV.x va de orilla a
//   orilla, UV.y son metros a lo largo; COLOR.rg es la dirección de la corriente y
//   COLOR.b el ancho entre 10 (COLOR.a: opacidad, para fundir las bocas). Espuma alrededor de sus obstáculos (`obs_from`,
//   `obs_count` dentro de `obstacles`).
// Estilo: fantasía estilizada, no dibujos planos ni foto. Turquesa en la orilla, azul hondo
// en medio, un toque verdoso; bandas suaves, brillos pequeños y rotos que bajan con el
// agua (nunca franjas largas: desde arriba parecían un rayo de luz), espuma a trozos.
// `tint` es el color base (gris con la Penumbra, azul al volver la vida); `tint.a` lo usa
// el vaciado del estanque para apagarla. `detail` = 0 con la calidad gráfica Baja.
// v0.97.0: la poza y el canal parecían hielo (un anillo de espuma blanca grueso y quebrado,
// vetas como grietas). La poza es honda y oscura en medio, con la orilla fina y rota, y
// donde cae la cascada (`source`, `churn` m) el agua bulle y abre anillos. El canal lleva
// hebras de espuma que corren con el agua. La cortina tiene láminas y hilos con fondo
// azul (antes, hilos claros sobre claro) y un labio de luz arriba (`radius` = su alto).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

instance uniform vec4 tint : source_color = vec4(0.45, 0.72, 0.95, 0.8);
instance uniform int kind = 0;
instance uniform vec3 origin = vec3(0.0);
instance uniform float radius = 3.6;
instance uniform vec2 flow = vec2(1.0, 0.0);
instance uniform int obs_from = 0;
instance uniform int obs_count = 0;
instance uniform vec3 source = vec3(0.0);
instance uniform float churn = 0.0;

// Espuma (tools/textures/make_water_foam.gd): rojo, red de celdas; verde, manchas suaves.
uniform sampler2D foam_tex : hint_default_black, repeat_enable, filter_linear_mipmap;
// Obstáculos: x, z, radio. Ondas: x, z, nacimiento (en `clock`), fuerza.
uniform vec4 obstacles[40];
uniform vec4 ripples[6];
uniform float clock = 0.0;
uniform float detail = 1.0;

const float RIPPLE_LIFE = 1.4;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Los tres tonos del agua a partir del color base; con la Penumbra (tint gris) se apagan.
vec3 water_color(float depth, float shade) {
	vec3 base = tint.rgb;
	vec3 shallow = mix(base * vec3(0.6, 0.98, 0.86), vec3(0.42, 0.72, 0.6) * dot(base, vec3(0.33)), 0.25);
	vec3 middle = base * vec3(0.42, 0.78, 0.7);
	vec3 deep = base * vec3(0.3, 0.5, 0.58);
	vec3 color = mix(shallow, middle, smoothstep(0.08, 0.5, depth));
	color = mix(color, deep, smoothstep(0.45, 0.95, depth));
	color *= shade;
	float saturation = (max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b))) / max(base.b, 0.01);
	float luma = dot(color, vec3(0.3, 0.55, 0.15));
	return mix(vec3(luma), color, clamp(saturation * 2.2, 0.0, 1.0));
}

// Brillos controlados: manchas suaves donde coinciden las dos capas, y chispas cortas
// (puntos de una tercera capa, más fina) sólo dentro de esas manchas. Todo baja con el agua.
float glints(vec4 a1, vec4 a2, vec4 a3) {
	float soft = smoothstep(0.66, 0.86, a1.g * 0.55 + a2.g * 0.55) * 0.14;
	float sparkle = smoothstep(0.86, 0.97, a3.g) * smoothstep(0.5, 0.8, a1.g * 0.7 + a2.g * 0.5) * 0.55;
	return (soft + sparkle) * detail;
}

// Ondas que se abren donde algo toca el agua (WaterFX.ripple).
float ripple_light(vec2 at) {
	if (detail < 0.5) {
		return 0.0;
	}
	float light = 0.0;
	for (int i = 0; i < 6; i++) {
		vec4 r = ripples[i];
		float age = clock - r.z;
		if (age < 0.0 || age > RIPPLE_LIFE) {
			continue;
		}
		float dist = length(at - r.xy);
		float fade = (1.0 - age / RIPPLE_LIFE) * r.w;
		float outer = 0.25 + age * 1.9;
		float inner = outer * 0.55;
		float width = 0.06 + age * 0.05;
		light += (1.0 - smoothstep(0.0, width, abs(dist - outer))) * fade * 0.8;
		light += (1.0 - smoothstep(0.0, width, abs(dist - inner))) * fade * 0.45;
		// v1.0.1: el chapoteo, una mancha de espuma de borde roto que se deshace en un cuarto
		// de segundo. Se lee desde la cámara; las gotas las tapa quien pisa.
		float young = 1.0 - smoothstep(0.05, 0.28, age);
		if (young > 0.0) {
			vec2 off = at - r.xy;
			float ragged = 0.3 + age * 1.6 + 0.07 * sin(atan(off.y, off.x + 0.00001) * 7.0 + r.z * 5.0);
			light += (1.0 - smoothstep(ragged * 0.7, ragged, dist)) * young * r.w;
		}
	}
	return light;
}

void fragment() {
	vec3 color = tint.rgb;
	float light = 0.0;
	float alpha = tint.a;
	float t = TIME;
	if (kind == 2) {
		// Cascada (v1.0): una lámina curva (ForestBuilder._fall_sheet). UV.x de lado a lado,
		// UV.y de 0 arriba a 1 abajo; `radius` = su alto. Antes era una caja con rayas
		// iguales (parecía una persiana).
		float u = UV.x;
		float v = UV.y;
		float drop = v * radius;
		// Cae cada vez más deprisa: la textura se estira abajo.
		float fall_y = drop * 0.11 - t * 0.9;
		float wide = texture(foam_tex, vec2(u * 2.1, fall_y * 0.55)).g;
		float thin = texture(foam_tex, vec2(u * 5.3 + 0.31, fall_y * 1.05 - t * 0.25)).g;
		float fine = texture(foam_tex, vec2(u * 11.0 + 0.7, fall_y * 1.7 - t * 0.4)).g;
		// Cuerpo: azul hondo entre láminas claras de distinto ancho.
		float sheets = smoothstep(0.42, 0.68, wide * 0.65 + thin * 0.45);
		float threads = smoothstep(0.6, 0.8, thin * 0.6 + fine * 0.55) * (0.5 + 0.5 * sheets);
		// Bandas que bajan (el agua llega a golpes), suaves y rotas.
		float band = smoothstep(0.75, 0.95, sin((drop * 1.3 - t * 5.0) + wide * 4.0) * 0.5 + 0.5) * 0.35;
		// Labio de luz arriba, ondulado; espuma blanca abajo, a trozos, que sube un poco.
		float lip = 1.0 - smoothstep(0.03, 0.1 + (wide - 0.5) * 0.06, v);
		// Espuma en grumos (textura sin estirar, que sube y bulle), no en picos.
		float puff = texture(foam_tex, vec2(u * 3.2 + 0.13, drop * 0.3 + t * 0.35)).g;
		float puff2 = texture(foam_tex, vec2(u * 6.1 + 0.52, drop * 0.55 + t * 0.6)).g;
		float foam_h = 0.84 - (puff - 0.5) * 0.16 - (puff2 - 0.5) * 0.08;
		float foam = smoothstep(foam_h, foam_h + 0.05, v);
		color = mix(water_color(0.95, 0.85), water_color(0.35, 1.0), sheets);
		color = mix(color, vec3(0.9, 0.97, 1.0) * dot(tint.rgb, vec3(0.2, 0.4, 0.4)) * 1.35, clamp(threads * 0.55 + band * sheets, 0.0, 1.0));
		light = lip * 0.8 + foam * 0.85 + threads * 0.15;
		// Bordes deshilachados: el agua se abre en hilos a los lados (no un canto recto).
		float side = min(u, 1.0 - u);
		float rag = 0.05 + (thin - 0.5) * 0.08 + (fine - 0.5) * 0.04 + v * 0.03;
		alpha = mix(0.82, 0.96, sheets) * smoothstep(rag, rag + 0.05, side);
		alpha = max(alpha, foam * smoothstep(0.0, 0.06, side) * 0.95);
		alpha *= min(1.0, tint.a / 0.8 + 0.2) * (tint.a < 0.5 ? tint.a / 0.5 : 1.0);
	} else {
		// Coordenadas de la corriente: x a lo ancho, y a lo largo (el agua va hacia +y).
		// v1.0: normalize de un vector nulo da NaN en GPU de móvil.
		vec2 dir = kind == 0 || length(flow) < 0.0001 ? vec2(0.0, 1.0) : normalize(flow);
		if (kind == 3) {
			vec2 along = COLOR.rg * 2.0 - 1.0;
			dir = length(along) < 0.0001 ? vec2(0.0, 1.0) : normalize(along);
		}
		vec2 side = vec2(-dir.y, dir.x);
		vec2 p = vec2(dot(world.xz, side), dot(world.xz, dir));
		if (kind == 3) {
			// Metros a lo ancho (desde el centro) y a lo largo del cauce: sigue la curva.
			p = vec2((UV.x - 0.5) * COLOR.b * 10.0, UV.y);
		}
		// edge: 0 en el centro, 1 en la orilla. speed: lo que avanza el agua.
		float edge;
		float speed;
		if (kind == 0) {
			edge = clamp(length(world.xz - origin.xz) / max(radius, 0.1), 0.0, 1.0);
			speed = 0.12;
		} else if (kind == 1) {
			// Media anchura del canal: 0,35 m desde su eje (`origin`).
			edge = clamp(abs(dot(world.xz - origin.xz, side)) / 0.35, 0.0, 1.0);
			speed = 1.8;
		} else {
			edge = clamp(abs(UV.x * 2.0 - 1.0), 0.0, 1.0);
			speed = mix(1.15, 0.45, edge * edge);
		}
		// La boca de un arroyo en el río (v1.0.1): ahí no hay orilla.
		float mouth = 0.0;
		if (kind == 3 && churn > 0.0) {
			mouth = 1.0 - smoothstep(churn * 0.5, churn, length(world.xz - source.xz));
			edge *= 1.0 - mouth * 0.55;
		}
		// Dos capas que bajan a distinto ritmo (la de encima algo de lado).
		vec2 q1 = p * vec2(0.2, 0.14) - vec2(0.0, t * speed * 0.14);
		vec2 q2 = p * vec2(0.27, 0.2) + vec2(0.37, 0.11) - vec2(t * 0.02, t * speed * 0.21);
		if (kind == 0) {
			q1 = world.xz * 0.22 + vec2(t * 0.015, t * 0.01);
			q2 = world.xz * 0.3 + vec2(0.37, 0.11) - vec2(t * 0.012, t * 0.02);
		}
		vec4 a1 = texture(foam_tex, q1);
		vec4 a2 = texture(foam_tex, q2);
		vec4 a3 = vec4(0.0);
		if (detail > 0.5) {
			a3 = texture(foam_tex, (kind == 0 ? world.xz : p) * vec2(1.7, 1.0) + vec2(0.61, 0.23) - vec2(0.0, t * (speed * 0.3 + 0.03)));
		}
		// Profundidad aparente: honda en medio, con el borde ondulado por las manchas.
		float depth = 1.0 - edge + (a1.g - 0.5) * 0.22;
		if (kind == 0) {
			// La poza es honda casi hasta la orilla.
			depth = 1.0 - smoothstep(0.55, 1.0, edge) + (a1.g - 0.5) * 0.18;
		}
		// Vetas largas de corriente, muy suaves (variación de brillo, no franjas).
		float vein = texture(foam_tex, p * vec2(0.45, 0.05) - vec2(0.0, t * speed * 0.05)).g;
		float shade = 0.9 + (a1.g * 0.6 + a2.g * 0.4) * 0.14 + (vein - 0.5) * 0.08;
		color = water_color(depth, shade);
		light = glints(a1, a2, a3);
		// Espuma: la red de una capa, cortada por la otra para que salga a trozos; en medio
		// casi nada, junto a la orilla mucha. Bordes suaves.
		float web = a1.r * (0.35 + a2.g * 0.9);
		float need = mix(1.15, 0.34, smoothstep(0.45, 0.98, edge));
		if (kind == 1) {
			need = 2.0;
		} else if (kind == 3) {
			// v1.0: en el río, manchas suaves pegadas a la orilla (la red de celdas parecía
			// grietas blancas a lo largo del cauce).
			web = a1.g * 0.6 + a2.g * 0.55;
			need = mix(2.0, 0.74, smoothstep(0.8, 0.97, edge));
		} else if (kind == 0) {
			web = a1.g * 0.6 + a2.g * 0.55;
			need = mix(2.0, 0.76, smoothstep(0.86, 0.99, edge));
		}
		// Donde cae la cascada: la poza bulle (espuma a trozos y anillos que se abren).
		float boil = 0.0;
		if (churn > 0.0 && kind == 0) {
			float from_fall = length(world.xz - source.xz);
			boil = 1.0 - smoothstep(churn * 0.35, churn, from_fall + (a2.g - 0.5) * 0.6);
			// Espuma en manchas (las capas suaves), no la red de celdas: ésa parecía grietas.
			float bubbles = smoothstep(0.58, 0.72, a1.g * 0.6 + a2.g * 0.6 + boil * 0.12);
			web = mix(web, bubbles * 1.2, boil);
			need = mix(need, 0.6, boil);
			light += smoothstep(0.86, 1.0, sin(from_fall * 4.5 - t * 3.2) * 0.5 + 0.5) * boil * 0.4 * detail;
			depth -= boil * 0.25;
		}
		float foam = smoothstep(need - 0.05, need + 0.04, web);
		// Donde se juntan las dos corrientes, espuma suelta.
		foam = max(foam, mouth * smoothstep(0.62, 0.74, a1.g * 0.6 + a2.g * 0.6) * 0.7);
		// Línea de orilla rota (en la poza, fina y a trozos: el anillo grueso parecía hielo).
		float shore = edge + (a2.r - 0.5) * 0.08 + a2.g * 0.05;
		if (kind == 0) {
			// v1.0.1: con las manchas suaves; la red de celdas dibujaba grietas de hielo.
			float lip = edge + (a2.g - 0.5) * 0.06 + (a1.g - 0.5) * 0.04;
			foam = max(foam, smoothstep(0.94, 0.965, lip) * (0.2 + 0.6 * smoothstep(0.35, 0.6, a1.g * 0.6 + a2.g * 0.5)));
		} else if (kind == 3) {
			// v1.0: orilla a trozos (la línea blanca seguida parecía hielo) y hebras de
			// corriente que bajan por el centro: se ve hacia dónde va el agua.
			float lip = edge + (a2.g - 0.5) * 0.05 + (a1.g - 0.5) * 0.03;
			float lace = smoothstep(0.35, 0.6, a1.g * 0.6 + a2.g * 0.5);
			foam = max(foam, smoothstep(0.925, 0.95, lip) * (0.3 + 0.6 * lace));
			float strand = texture(foam_tex, vec2(p.x * 0.55 + 0.21, p.y * 0.06 - t * speed * 0.09)).g;
			float current = smoothstep(0.7, 0.82, strand) * (1.0 - smoothstep(0.35, 0.8, edge)) * 0.3 * detail;
			light += current;
		} else {
			foam = max(foam, smoothstep(0.9, 0.95, shore));
		}
		if (kind == 1) {
			// Canal: hebras de espuma que corren con el agua (la red de celdas parecía grietas).
			float strand = texture(foam_tex, vec2(p.x * 1.6, p.y * 0.16 - t * 0.8)).g;
			foam = max(foam * 0.6, smoothstep(0.62, 0.76, strand) * 0.55);
		}
		if (kind == 0) {
			// Anillos suaves que salen del centro del estanque.
			float dist = length(world.xz - origin.xz);
			light += smoothstep(0.93, 1.0, sin(dist * 3.0 - t * 1.6) * 0.5 + 0.5) * (1.0 - edge) * 0.15 * detail;
		}
		if (kind == 3 && detail > 0.5) {
			// Piedras y postes: anillo de espuma, ondas que laten y estela río abajo.
			for (int i = obs_from; i < obs_from + obs_count; i++) {
				vec4 o = obstacles[i];
				vec2 d = world.xz - o.xy;
				float dist = length(d);
				if (dist > o.z + 3.2) {
					continue;
				}
				float jag = (a2.r - 0.5) * 0.14 + (a1.g - 0.5) * 0.1;
				float ring = 1.0 - smoothstep(o.z + 0.06, o.z + 0.26 + jag, dist);
				float along = dot(d, dir);
				float across = abs(dot(d, side));
				float spread = o.z * 0.75 + max(along, 0.0) * 0.2;
				float wake = step(0.0, along) * (1.0 - smoothstep(spread, spread + 0.2, across)) * exp(-along * 1.1);
				// Estela en hebras a lo largo de la corriente (no la red de celdas).
				float strand = texture(foam_tex, vec2(dot(world.xz, side) * 0.9, along * 0.12 - t * 0.35)).g;
				wake *= smoothstep(0.45, 0.7, strand) * 0.75;
				foam = max(foam, max(ring, wake));
				float pulse = smoothstep(0.82, 0.96, sin(dist * 8.0 - t * 4.5) * 0.5 + 0.5);
				light += pulse * (1.0 - smoothstep(o.z, o.z + 0.9, dist)) * 0.3;
			}
		}
		light += ripple_light(world.xz);
		vec3 foam_color = mix(vec3(0.86, 0.93, 0.95), vec3(dot(tint.rgb, vec3(0.33))), 0.25) * 1.08;
		color = mix(color, foam_color, foam * 0.85);
		// Transparente en lo poco hondo (se ve el lecho), opaca en medio y en la espuma.
		float clear = kind == 0 ? smoothstep(0.7, 1.0, edge) : smoothstep(0.35, 1.0, edge);
		alpha = mix(0.92, 0.5, clear) * tint.a / 0.8;
		if (kind == 1) {
			alpha = 0.85 * tint.a / 0.8;
		}
		// En la cascada la espuma también se aclara con el tinte (v0.85.0: con el héroe
		// detrás, la cortina se vuelve casi transparente).
		alpha = mix(alpha, 0.95 * min(1.0, tint.a / 0.8 + (kind == 1 ? 0.0 : 0.2)), foam);
		if (kind == 3) {
			// Borde irregular y suave contra la arena de la orilla (no una línea de regla).
			float rim_cut = 0.955 + (a2.g - 0.5) * 0.07 + (a1.r - 0.5) * 0.03;
			alpha *= 1.0 - smoothstep(rim_cut, rim_cut + 0.04, edge);
			// COLOR.a: las bocas de un arroyo se funden con el agua a la que llegan (v1.0.1).
			alpha *= COLOR.a;
		}
	}
	ALBEDO = mix(color, vec3(0.92, 0.98, 1.0), clamp(light, 0.0, 1.0) * 0.75);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
