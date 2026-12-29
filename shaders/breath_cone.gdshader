// Abanico del aliento de Sylvaryn (v1.0.1). Cargando habla como los demás avisos de peligro
// (ground_marker, estilo 1): rojo, filo de tinta y un relleno que llega al borde justo cuando
// empieza. Soplando (firing = 1), lenguas de esporas que corren hacia fuera dentro del mismo
// borde: la zona que hace daño no cambia de forma. Antes, un triángulo verde liso.
// UV: la posición en el suelo, con el Draco en (0,5; 0,5) y radio 0,5.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform float half_angle = 0.5;
uniform float progress = 0.0;
uniform float firing = 0.0;

// En lineal, como los colores que llegan por `source_color`.
const vec3 INK = vec3(0.09, 0.02, 0.04);
const vec3 DANGER = vec3(1.0, 0.073, 0.04);
const vec3 SPORE = vec3(0.34, 0.72, 0.035);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float angle = atan(p.x, p.y + 0.00001);
	// Distancia al borde más cercano (el arco o los lados), en fracción del radio.
	float side = (half_angle - abs(angle)) * d;
	float border = min(side, 1.0 - d);
	float ink = 1.0 - smoothstep(0.008, 0.014, border);
	float rim = 1.0 - smoothstep(0.035, 0.045, border);
	float done = 1.0 - smoothstep(progress - 0.02, progress, d);
	float front = smoothstep(progress - 0.06, progress, d) * (1.0 - smoothstep(progress, progress + 0.015, d));
	vec3 warn = mix(DANGER * 0.72, DANGER, done);
	float warn_alpha = 0.3 + 0.32 * done + 0.3 * front;
	// Lenguas: bandas que corren hacia fuera y serpentean.
	float wave = sin(angle * 17.0 + sin(d * 9.0 - TIME * 7.0) * 1.4) * 0.5 + 0.5;
	float run = sin(d * 15.0 - TIME * 16.0 + angle * 5.0) * 0.5 + 0.5;
	float tongue = smoothstep(0.42, 0.62, wave * 0.65 + run * 0.35);
	vec3 breath = mix(SPORE * 0.55, SPORE, tongue);
	breath = mix(breath, vec3(0.8, 1.0, 0.34), smoothstep(0.72, 0.86, wave * 0.65 + run * 0.35));
	float breath_alpha = (0.34 + 0.42 * tongue) * smoothstep(0.02, 0.18, d);
	vec3 color = mix(warn, breath, firing);
	color = mix(color, mix(DANGER, vec3(1.0, 0.9, 0.7), 0.28), max(rim, front * (1.0 - firing)));
	ALBEDO = mix(color, INK, ink);
	ALPHA = clamp(max(mix(warn_alpha, breath_alpha, firing), rim * 0.92), 0.0, 1.0) * smoothstep(0.0, 0.1, d);
}
