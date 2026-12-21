shader_type spatial;
// Tajo del arma (v0.66.0): una media luna que se dibuja al paso de la hoja. La cabeza
// avanza por el arco (UV.x de 0 a 1) con un filo blanco y caliente; detrás, el cuerpo
// del color del arma se apaga hacia la cola. `progress` va de 0 a ~1,6: la cabeza sale
// por el final y la cola la sigue, así que el tajo se borra solo, sin quedarse quieto.
// UV.y: 0 en el borde de dentro, 1 en el filo de fuera.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(0.75, 0.92, 1.0, 1.0);
instance uniform float progress = 0.0;
// Largo de la estela (en fracción del arco).
instance uniform float tail = 0.55;

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float head = progress;
	float back = head - tail;
	// A lo largo: sube de la cola a la cabeza y corta suave justo delante de la cabeza.
	float along = smoothstep(back, head, u) * (1.0 - smoothstep(head - 0.02, head + 0.03, u));
	// Las puntas del arco se afilan.
	float ends = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u));
	// De través: casi todo en el filo de fuera, con un borde nítido.
	float edge = smoothstep(0.0, 0.85, v) * (1.0 - smoothstep(0.93, 1.0, v));
	float body = pow(edge, 1.6);
	// Núcleo blanco: filo exterior cerca de la cabeza.
	float core = smoothstep(0.7, 0.92, v) * (1.0 - smoothstep(0.95, 1.0, v)) * smoothstep(head - 0.22, head - 0.02, u);
	float strength = along * ends;
	vec3 color = tint.rgb * 1.5 * body + vec3(1.0, 0.98, 0.92) * core * 1.6;
	// v0.83.0: limitado (un valor mal leído no puede volverse una mancha de luz).
	ALBEDO = clamp(color, vec3(0.0), vec3(3.0));
	ALPHA = clamp(strength * clamp(tint.a, 0.0, 1.0), 0.0, 1.0);
}
