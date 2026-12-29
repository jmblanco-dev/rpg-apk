// Marcador plano en el suelo: anillo + relleno radial.
// Se usa para la telegrafía de ataques enemigos (fill 0→1), el anillo de
// objetivo (fill = 0) y las ondas expansivas. Los parámetros son por
// instancia: todas las instancias comparten un único material.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

instance uniform vec4 tint : source_color = vec4(1.0, 0.3, 0.25, 0.9);
instance uniform float fill = 0.0;
// Ancho del anillo en fracción del radio (0 = el de siempre, ring_width). La onda dorada
// de la vuelta del color (v0.63.1) lo ajusta cada fotograma para que mida lo mismo en
// metros aunque el anillo crezca hasta 70 m: antes era una franja de 9 m que tapaba todo.
instance uniform float band = 0.0;
uniform float ring_width = 0.09;
// v1.0.1 (CombatFX.Marker): 0 zona, 1 peligro, 2 objetivo, 3 aura de élite. Uno por material.
uniform int style = 0;

const vec3 INK = vec3(0.09, 0.02, 0.04);

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d > 1.0) {
		discard;
	}
	float turn = atan(UV.y - 0.5, UV.x - 0.5 + 0.00001) / 6.28318 + 0.5;
	if (style == 1) {
		// Peligro: filo de tinta por fuera (lo separa de la arena y de la hierba), aro claro,
		// muescas hacia dentro y relleno que llega al aro justo cuando cae el golpe.
		float ink = smoothstep(0.945, 0.96, d);
		float rim = smoothstep(0.84, 0.86, d);
		float teeth = step(abs(fract(turn * 16.0) - 0.5), 0.5 - 0.32 - (0.86 - d) * 2.0) * step(0.77, d);
		float done = 1.0 - smoothstep(fill - 0.015, fill, d);
		float front = smoothstep(fill - 0.07, fill, d) * (1.0 - smoothstep(fill, fill + 0.015, d));
		vec3 color = mix(tint.rgb * 0.72, tint.rgb, done);
		color = mix(color, mix(tint.rgb, vec3(1.0, 0.9, 0.7), 0.28), max(front, max(rim, teeth)));
		ALBEDO = mix(color, INK, ink);
		float inside = 0.32 + 0.34 * done + 0.3 * front;
		ALPHA = clamp(max(max(inside, max(rim, teeth) * 0.95), ink * 0.9), 0.0, 1.0) * tint.a;
	} else if (style == 2) {
		// Objetivo: cuatro arcos cortos con filo; por dentro, nada.
		float arc = abs(fract(turn * 4.0 + 0.5) - 0.5);
		float on = 1.0 - smoothstep(0.17, 0.19, arc);
		float line = smoothstep(0.84, 0.86, d) * (1.0 - smoothstep(0.95, 0.97, d));
		float edge_ink = smoothstep(0.79, 0.81, d) * (1.0 - smoothstep(0.985, 1.0, d)) * (1.0 - smoothstep(0.195, 0.21, arc));
		ALBEDO = mix(INK, tint.rgb, line * on);
		ALPHA = max(line * on, edge_ink * 0.55) * tint.a;
	} else if (style == 3) {
		// Aura: trazos finos que giran y un velo que se apaga hacia dentro.
		float dash = smoothstep(0.24, 0.28, abs(fract(turn * 12.0 + TIME * 0.35) - 0.5));
		float line = smoothstep(0.88, 0.9, d) * (1.0 - smoothstep(0.96, 0.98, d));
		ALBEDO = tint.rgb;
		ALPHA = max(line * dash * 0.9, smoothstep(0.45, 1.0, d) * 0.22) * tint.a;
	} else {
		float ring = smoothstep(1.0 - ring_width - 0.04, 1.0 - ring_width, d) * (1.0 - smoothstep(0.96, 1.0, d));
		if (band > 0.0) {
			ring = smoothstep(1.0 - band, 1.0 - band * 0.35, d) * (1.0 - smoothstep(1.0 - band * 0.2, 1.0, d));
		}
		float active = step(0.001, fill);
		float base_disc = 0.16 * active;
		float filled = (1.0 - smoothstep(fill - 0.02, fill, d)) * 0.38 * active;
		float edge = smoothstep(fill - 0.08, fill, d) * (1.0 - smoothstep(fill, fill + 0.02, d)) * 0.6 * active;
		float alpha = max(ring, base_disc + filled + edge);
		ALBEDO = tint.rgb;
		ALPHA = clamp(alpha, 0.0, 1.0) * tint.a;
	}
}
