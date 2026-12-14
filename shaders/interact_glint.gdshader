// Brillo de «esto se puede usar» bajo cofres, palancas, semillas… (Interactable.glint).
// Anillo suave que late con TIME: no gasta CPU ni partículas, y todas las instancias
// comparten un material (el color y el desfase van por instancia). Es unshaded y no
// incluye la Penumbra: así resalta sobre el bosque gris.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.4, 0.55);
instance uniform float phase = 0.0;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d > 1.0) {
		discard;
	}
	float pulse = 0.5 + 0.5 * sin(TIME * 2.4 + phase);
	float ring_at = 0.72 + 0.12 * pulse;
	float ring = exp(-pow((d - ring_at) / 0.09, 2.0));
	float core = (1.0 - smoothstep(0.0, 0.8, d)) * 0.22;
	float fade = 1.0 - smoothstep(0.88, 1.0, d);
	ALBEDO = tint.rgb;
	ALPHA = clamp((ring * (0.55 + 0.45 * pulse) + core) * fade, 0.0, 1.0) * tint.a;
}
