// Brillo de «esto se puede usar» bajo cofres, palancas, semillas… (Interactable.glint).
// Anillo suave que late con TIME: no gasta CPU ni partículas, y todas las instancias
// comparten un material por color. Es unshaded y no incluye la Penumbra: así resalta sobre
// el bosque gris. v0.83.0: sin parámetros por instancia (en algunas GPU de Android llegaban
// mal y el anillo aditivo se volvía una mancha de luz que no se iba hasta reiniciar). El
// desfase sale de la posición y todo se limita.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.4, 0.55);

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d > 1.0) {
		discard;
	}
	float phase = mod(abs(NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z), 6.2832);
	float pulse = 0.5 + 0.5 * sin(TIME * 2.4 + phase);
	float ring_at = 0.72 + 0.12 * pulse;
	// v1.0: x * x y no pow(x, 2.0): con base negativa, pow da NaN en muchas GPU de móvil y
	// el resplandor (glow) lo extendía en franjas de luz amarilla por media pantalla.
	float x = (d - ring_at) / 0.09;
	float ring = exp(-x * x);
	float core = (1.0 - smoothstep(0.0, 0.8, d)) * 0.22;
	float fade = 1.0 - smoothstep(0.88, 1.0, d);
	ALBEDO = clamp(tint.rgb, vec3(0.0), vec3(1.0));
	ALPHA = clamp((ring * (0.55 + 0.45 * pulse) + core) * fade, 0.0, 1.0) * clamp(tint.a, 0.0, 1.0);
}
