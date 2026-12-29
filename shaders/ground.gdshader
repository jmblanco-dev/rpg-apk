// Suelo de la arena. Los colores se calculan por píxel a partir de una
// máscara horneada por ArenaBuilder (R = camino, G = variación de hierba,
// B = manchas de hierba oscura, A = zona exterior). Los umbrales sobre la
// máscara interpolada dan bordes de camino nítidos y redondeados.
shader_type spatial;
render_mode cull_back;

uniform sampler2D mask : filter_linear, repeat_disable;
// Con el mapa por trozos (bosque de la región 1, v0.52.0) no hay una máscara para todo el
// mapa: cada trozo lleva los mismos cuatro canales en el color de sus vértices.
uniform bool vertex_mask = false;
// xy = esquina mínima (x, z) en el mundo; zw = tamaño.
uniform vec4 bounds = vec4(-44.0, -44.0, 88.0, 88.0);

uniform vec4 grass_light : source_color = vec4(0.6, 0.84, 0.32, 1.0);
uniform vec4 grass_base : source_color = vec4(0.5, 0.77, 0.29, 1.0);
uniform vec4 grass_patch : source_color = vec4(0.4, 0.68, 0.26, 1.0);
uniform vec4 grass_outer : source_color = vec4(0.3, 0.55, 0.27, 1.0);
uniform vec4 sand : source_color = vec4(0.98, 0.83, 0.58, 1.0);
uniform vec4 sand_center : source_color = vec4(1.0, 0.88, 0.66, 1.0);
uniform vec4 sand_edge : source_color = vec4(0.86, 0.7, 0.45, 1.0);

// Detalle pintado (v0.68.0), todo en el mundo y sin texturas: manchas grandes de tono
// (más cálido o más frío), trazos cortos de pincel sobre la hierba y, en la arena del
// desierto, ondas del viento. `detail` = 0 lo apaga.
uniform float detail = 1.0;
uniform bool ripples = false;
// Pradera (v0.90.0, bosque y claro): motas de flores en manchas sueltas, bordes de camino
// irregulares y guijarros junto al camino. 0 = apagado (Plaza, dunas, calidad baja).
uniform float meadow = 0.0;
// Suelo de interiores y desierto (v0.94.0): 0 = nada; 1 = losas (templo); 2 = cantos y
// musgo (cueva, Hondonada); 3 = cantos sueltos en la arena (dunas). `moss_color`: el musgo.
uniform int floor_detail = 0;
uniform vec4 moss_color : source_color = vec4(0.32, 0.42, 0.26, 1.0);
// Tono de la hierba de cada paraje (v1.0.1, bosque): xy = centro, z = radio, w = metros en
// que se funde. `zone_tints`: rgb multiplica a la hierba, a = cuántas flores quedan. Se
// calcula por vértice: no cuesta nada por píxel.
uniform int zone_count = 0;
uniform vec4 zones[6];
uniform vec4 zone_tints[6];
const vec2 STROKE_WIND = vec2(0.928, 0.371);

#include "res://shaders/toon_light.gdshaderinc"
#include "res://shaders/penumbra.gdshaderinc"
#include "res://shaders/gust.gdshaderinc"

// Sombras de nubes (v0.97.1, CloudShadows): antes eran un Decal de 96 m que en algunos
// móviles se pintaba mal (todo lo que tocaba, héroe incluido, salía amarillo pálido con
// un borde recto). Ahora las pinta el suelo. xy = desplazamiento del viento (m),
// z = fuerza (0 = sin nubes), w = metros que mide un periodo del dibujo.
uniform sampler2D cloud_tex : hint_default_transparent, filter_linear, repeat_enable;
uniform vec4 cloud = vec4(0.0);
uniform vec3 cloud_shade : source_color = vec3(0.16, 0.18, 0.32);

varying vec3 world_position;
varying vec4 zone_tint;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	zone_tint = vec4(1.0);
	for (int i = 0; i < zone_count; i++) {
		float d = distance(world_position.xz, zones[i].xy);
		zone_tint = mix(zone_tint, zone_tints[i], 1.0 - smoothstep(zones[i].z, zones[i].z + zones[i].w, d));
	}
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Un trazo corto por celda (sin salir de ella: una sola evaluación por capa). Devuelve la
// cobertura; `tone` > 0 = trazo claro, < 0 = oscuro.
float stroke_layer(vec2 p, float size, float seed, out float tone) {
	vec2 cell = floor(p / size);
	float h1 = hash12(cell + seed);
	float h2 = hash12(cell + seed + 17.0);
	float h3 = hash12(cell + seed + 41.0);
	tone = h3 > 0.55 ? 1.0 : -1.0;
	if (h1 > 0.62) {
		return 0.0;
	}
	vec2 center = (cell + 0.5 + (vec2(h1, h2) - 0.5) * 0.35) * size;
	float angle = atan(STROKE_WIND.y, STROKE_WIND.x) + (h2 - 0.5) * 0.9;
	vec2 along = vec2(cos(angle), sin(angle));
	float half_length = size * (0.24 + h3 * 0.12);
	vec2 d = p - center;
	float t = clamp(dot(d, along), -half_length, half_length);
	// Más fino en las puntas.
	float width = size * 0.075 * (1.0 - pow(abs(t) / half_length, 2.0) * 0.7);
	float dist = length(d - along * t) - width;
	float aa = max(fwidth(dist), 0.0001);
	return 1.0 - smoothstep(-aa, aa, dist);
}

// Canto suelo: una piedra pequeña por celda con probabilidad `chance` (sin ramas: fwidth
// dentro de un `if` por celda deja una retícula). Devuelve la cobertura y su tono.
float pebble_layer(vec2 p, float size, float seed, float chance, out float tone) {
	vec2 cell = floor(p / size);
	float h1 = hash12(cell + seed);
	float h2 = hash12(cell + seed + 7.0);
	float h3 = hash12(cell + seed + 19.0);
	tone = h3;
	vec2 center = (cell + 0.5 + (vec2(h2, h3) - 0.5) * 0.5) * size;
	float dist = length((p - center) * vec2(1.0, 1.25)) - size * (0.12 + h2 * 0.1);
	return (1.0 - smoothstep(-0.012, 0.012, dist)) * step(h1, chance);
}

vec3 apply_floor_detail(vec3 color, vec2 p, float path) {
	if (floor_detail == 1) {
		// Losas a hilo (filas desplazadas media losa), junta oscura, tono propio y alguna
		// rota. Musgo en las juntas por manchas.
		const float TILE = 1.6;
		vec2 q = p / TILE;
		q.x += step(0.5, fract(floor(q.y) * 0.5)) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * TILE;
		float aa = max(fwidth(edge), 0.0001);
		float joint = 1.0 - smoothstep(0.035, 0.035 + aa * 1.5, edge);
		float tone = hash12(cell + 3.0);
		color *= 0.93 + tone * 0.14;
		// Biselado: el borde de cada losa algo más claro arriba a la izquierda.
		float bevel = (1.0 - smoothstep(0.06, 0.16, f.y * TILE)) * (1.0 - joint);
		color *= 1.0 + bevel * 0.06;
		// Grieta: una de cada nueve losas, una línea fina con un ángulo propio.
		float angle = hash12(cell + 11.0) * 3.1416;
		vec2 along = vec2(cos(angle), sin(angle));
		vec2 d = (f - 0.5) * TILE;
		float crack_dist = abs(dot(d, vec2(-along.y, along.x)) + sin(dot(d, along) * 6.0) * 0.04);
		float crack = (1.0 - smoothstep(0.012, 0.03, crack_dist)) * step(hash12(cell + 23.0), 0.11) * step(abs(dot(d, along)), TILE * 0.38);
		color = mix(color, color * 0.6, max(joint, crack * 0.8));
		float moss = smoothstep(0.55, 0.75, value_noise(p * 0.35 + 5.0));
		color = mix(color, moss_color.rgb, joint * moss * 0.85);
		return color;
	}
	float tone;
	float chance = floor_detail == 3 ? 0.1 : 0.22;
	float stones = pebble_layer(p, floor_detail == 3 ? 0.9 : 0.7, 31.0, chance, tone);
	float off_path = 1.0 - smoothstep(0.42, 0.56, path);
	// Cantos más claros que el suelo (en la cueva oscura, si no, no se ven), con su tono.
	vec3 stone = floor_detail == 3 ? mix(vec3(0.62, 0.56, 0.5), vec3(0.78, 0.7, 0.6), tone) : color * mix(0.85, 1.55, tone);
	if (floor_detail == 2) {
		// Musgo por manchas, más fuera de los caminos.
		float moss = smoothstep(0.52, 0.72, value_noise(p * 0.22 + 13.0)) * off_path;
		color = mix(color, moss_color.rgb, moss * 0.65);
		float small;
		float grit = pebble_layer(p + 0.3, 0.35, 47.0, 0.25, small);
		color = mix(color, color * mix(0.78, 1.15, small), grit * 0.8);
	}
	return mix(color, stone, stones * (floor_detail == 3 ? off_path : 1.0));
}

void fragment() {
	vec2 uv = (world_position.xz - bounds.xy) / bounds.zw;
	vec4 m = vertex_mask ? COLOR : texture(mask, uv);
	vec3 grass = mix(grass_base.rgb, grass_light.rgb, smoothstep(0.35, 0.75, m.g));
	grass = mix(grass, grass_patch.rgb, smoothstep(0.56, 0.6, m.b) * 0.9);
	grass = mix(grass, grass_outer.rgb, m.a);
	grass *= zone_tint.rgb;
	vec2 p = world_position.xz;
	if (detail > 0.0) {
		// Manchas grandes: unas zonas tiran a amarillo cálido y otras a verde frío.
		float big = value_noise(p * 0.09) * 0.65 + value_noise(p * 0.23 + 7.3) * 0.35;
		vec3 warm = grass * vec3(1.07, 1.04, 0.84);
		vec3 cool = grass * vec3(0.9, 0.97, 1.02);
		grass = mix(grass, mix(cool, warm, smoothstep(0.25, 0.75, big)), 0.75 * detail);
		if (ripples) {
			// Ondas de arena perpendiculares al viento, dobladas por el ruido.
			vec2 across = vec2(-STROKE_WIND.y, STROKE_WIND.x);
			float bend = value_noise(p * 0.18) * 3.2 + value_noise(p * 0.6) * 0.6;
			float phase = (dot(p, STROKE_WIND) + bend) / 0.95;
			float wave = fract(phase);
			float aa = max(fwidth(phase), 0.0001) * 1.5;
			// Cresta: una línea de sombra fina y una franja clara justo antes.
			float shade = smoothstep(0.78 - aa, 0.78 + aa, wave) * (1.0 - smoothstep(0.9 - aa, 0.9 + aa, wave));
			float lit = smoothstep(0.55 - aa, 0.55 + aa, wave) * (1.0 - smoothstep(0.78 - aa, 0.78 + aa, wave));
			float fade = smoothstep(0.3, 0.6, value_noise(p * 0.11 + 3.1));
			grass *= 1.0 - shade * 0.13 * fade * detail;
			grass *= 1.0 + lit * 0.05 * fade * detail;
		} else {
			// Trazos de pincel: dos capas desfasadas, unos claros y otros oscuros.
			float tone_a;
			float tone_b;
			float a = stroke_layer(p, 0.62, 0.0, tone_a);
			float b = stroke_layer(p + vec2(0.31, 0.2), 0.62, 9.0, tone_b);
			float patchy = smoothstep(0.2, 0.7, value_noise(p * 0.35 + 11.0));
			float k = 0.55 + patchy * 0.45;
			grass *= 1.0 + (a * tone_a * (tone_a > 0.0 ? 0.11 : 0.13) + b * tone_b * (tone_b > 0.0 ? 0.11 : 0.13)) * k * detail;
		}
	}
	float path = m.r;
	float flowers = 0.0;
	if (meadow > 0.0) {
		// Flores: una por celda como mucho, sólo dentro de manchas de pradera. Todo se
		// calcula sin ramas: fwidth dentro de un `if` por celda dejaba una retícula.
		float field = smoothstep(0.58, 0.8, value_noise(p * 0.11 + 21.0));
		vec2 cell = floor(p / 0.55);
		float h1 = hash12(cell + 5.0);
		float h2 = hash12(cell + 13.0);
		float h3 = hash12(cell + 29.0);
		vec2 center = (cell + 0.5 + (vec2(h2, h3) - 0.5) * 0.6) * 0.55;
		float dist = length(p - center) - (0.07 + h2 * 0.05);
		float bloom = (1.0 - smoothstep(-0.012, 0.012, dist)) * step(h1, 0.32 * field);
		vec3 petal = h3 < 0.45 ? vec3(0.97, 0.95, 0.88) : (h3 < 0.8 ? vec3(1.0, 0.84, 0.32) : vec3(0.78, 0.6, 0.95));
		flowers = bloom * meadow * step(h2, zone_tint.a);
		// La racha que cruza la pradera la aclara un poco (la misma que mece la hierba).
		grass *= 1.0 + 0.09 * wind_gust(p, TIME) * meadow;
		grass = mix(grass, petal, flowers);
		// Trébol: manchas más oscuras y frías, de otro tamaño que las de tono.
		float clover = smoothstep(0.62, 0.7, value_noise(p * 0.3 + 47.0));
		grass = mix(grass, grass * vec3(0.82, 0.92, 0.88), clover * 0.6 * meadow);
		// Bordes del camino irregulares (antes, curvas perfectas).
		path += (value_noise(p * 1.6) - 0.5) * 0.09 * meadow;
	}
	// Camino: borde algo más oscuro (sombra del escalón) y centro más claro.
	float edge = smoothstep(0.42, 0.46, path);
	float inner = smoothstep(0.5, 0.56, path);
	vec3 path_color = mix(sand.rgb, sand_center.rgb, smoothstep(0.75, 1.0, m.r));
	vec3 color = mix(grass, sand_edge.rgb, edge);
	color = mix(color, path_color, inner);
	if (meadow > 0.0) {
		// Guijarros sueltos a lo largo del borde del camino (sin ramas, como las flores).
		float border = smoothstep(0.36, 0.44, path) * (1.0 - smoothstep(0.6, 0.7, path));
		vec2 cell = floor(p / 0.42);
		float h1 = hash12(cell + 61.0);
		float h2 = hash12(cell + 67.0);
		vec2 center = (cell + 0.5 + (vec2(h1, h2) - 0.5) * 0.5) * 0.42;
		float dist = length((p - center) * vec2(1.0, 1.3)) - (0.06 + h2 * 0.05);
		float stone = (1.0 - smoothstep(-0.012, 0.012, dist)) * step(hash12(cell + 71.0), 0.4 * border);
		vec3 pebble = mix(vec3(0.62, 0.6, 0.56), vec3(0.78, 0.74, 0.66), h2);
		color = mix(color, pebble, stone * meadow);
	}
	if (floor_detail > 0) {
		color = apply_floor_detail(color, p, m.r);
	}
	if (penumbra > 0.0) {
		vec3 glow = vec3(0.0);
		float dim;
		color = apply_penumbra_dim(color, world_position, glow, dim);
		// En gris, hierba y camino tenían casi la misma luz y el camino se perdía:
		// la hierba se oscurece, el borde del camino se marca y el centro guarda
		// algo de su tono cálido (v0.50.2).
		color *= mix(1.0, 0.8, dim * (1.0 - edge));
		color = mix(color, color * 0.62, dim * edge * (1.0 - inner));
		color = mix(color, path_color * 0.92, dim * inner * 0.32);
		// Bajo la Penumbra las flores están mustias: casi del tono de la hierba gris.
		color = mix(color, color * 0.72, flowers * dim);
		EMISSION = glow;
	}
	if (cloud.z > 0.0) {
		float cover = texture(cloud_tex, (world_position.xz - cloud.xy) / cloud.w).a;
		color = mix(color, cloud_shade, cover * cloud.z);
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
