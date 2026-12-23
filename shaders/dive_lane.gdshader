// Franja del picado del Draco (v1.0): bordes marcados, flechas que corren en el sentido
// del picado y un relleno que avanza desde el Draco hasta el final mientras carga.
// Al fijarse la dirección (locked = 1) se aviva y parpadea.
// UV.y va de 0 (bajo el Draco) a 1 (el final, donde aterriza).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec4 tint : source_color = vec4(1.0, 0.25, 0.2, 1.0);
// Largo y ancho en metros (para que las flechas no se estiren con la franja).
uniform float lane_length = 10.0;
uniform float lane_width = 3.4;
uniform float progress = 0.0;
uniform float locked = 0.0;

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float along = UV.y * lane_length;
	// Bordes: una línea de ~0,18 m a cada lado.
	float edge_w = 0.18 / max(lane_width, 0.1);
	float edge = smoothstep(1.0 - edge_w * 2.0, 1.0 - edge_w, across);
	// Flechas en V (apuntan hacia el final) que corren hacia delante.
	float speed = mix(2.5, 7.0, locked);
	float chevron = fract((along + across * lane_width * 0.45 - TIME * speed) / 1.8);
	float arrow = smoothstep(0.55, 0.62, chevron) * (1.0 - smoothstep(0.82, 0.88, chevron));
	arrow *= 1.0 - smoothstep(0.75, 0.9, across);
	// Lo ya cargado (desde el Draco hasta progress) se ve más lleno.
	float charged = 1.0 - smoothstep(progress - 0.02, progress, UV.y);
	float blink = locked * (0.5 + 0.5 * sin(TIME * 22.0));
	float alpha = 0.12 + 0.16 * charged + 0.45 * edge + (0.22 + 0.2 * locked) * arrow * (0.4 + 0.6 * charged);
	alpha += 0.12 * blink * charged;
	// Se apaga suave en los extremos.
	alpha *= smoothstep(0.0, 0.04, UV.y) * (1.0 - smoothstep(0.97, 1.0, UV.y));
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.85, 0.7), 0.35 * edge + 0.25 * blink * edge);
	ALPHA = clamp(alpha, 0.0, 1.0) * tint.a;
}
