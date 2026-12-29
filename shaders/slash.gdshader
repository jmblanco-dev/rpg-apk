shader_type spatial;
// Tajo del arma (v0.66.0): una media luna que se dibuja al paso de la hoja. La cabeza
// avanza por el arco (UV.x de 0 a 1) con un filo blanco y caliente; detrás, el cuerpo
// del color del arma se apaga hacia la cola. `progress` va de 0 a ~1,6: la cabeza sale
// por el final y la cola la sigue, así que el tajo se borra solo, sin quedarse quieto.
// UV.y: 0 en el borde de dentro, 1 en el filo de fuera.
// v0.88.0: mezcla normal en vez de aditiva (sobre la hierba clara la suma se lavaba y el
// tajo casi no se veía) y un borde oscuro fino por fuera, como el contorno toon.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

const vec3 EDGE_DARK = vec3(0.14, 0.08, 0.1);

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
	float along = sqrt(smoothstep(back, head, u)) * (1.0 - smoothstep(head - 0.02, head + 0.03, u));
	// Las puntas del arco se afilan.
	float ends = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u));
	// De través: cuerpo hacia el filo de fuera y, en el borde, una raya oscura fina.
	float body = smoothstep(0.0, 0.4, v) * (1.0 - smoothstep(0.84, 0.87, v));
	float rim = smoothstep(0.84, 0.87, v) * (1.0 - smoothstep(0.98, 1.0, v));
	// Núcleo blanco: junto al filo, cerca de la cabeza.
	float core = smoothstep(0.5, 0.8, v) * (1.0 - smoothstep(0.84, 0.87, v)) * smoothstep(head - 0.35, head - 0.02, u);
	float strength = along * ends * clamp(tint.a, 0.0, 1.0);
	// v1.0.1: el cuerpo, más saturado que el tinte (los tintes pálidos se perdían en la
	// hierba); el blanco queda sólo junto al filo.
	vec3 base = clamp(tint.rgb, vec3(0.0), vec3(1.0));
	vec3 color = mix(base * base * mix(vec3(0.8), vec3(1.0), base), vec3(1.0, 0.98, 0.94), core);
	color = mix(color, EDGE_DARK, rim);
	ALBEDO = color;
	ALPHA = clamp(strength * max(body + core * 0.3, rim * 0.9), 0.0, 1.0);
}
