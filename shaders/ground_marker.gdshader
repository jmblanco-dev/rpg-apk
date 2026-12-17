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

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d > 1.0) {
		discard;
	}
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
