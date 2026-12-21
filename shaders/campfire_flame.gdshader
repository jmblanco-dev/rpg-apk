shader_type spatial;
// Llama de fogata (v0.83.0): una lengua de fuego que se mece, crece y encoge. El color va
// de `core` (abajo, dentro) a `tip` (arriba) y se desvanece en la punta. Sin aditivo: no
// suma brillo sobre lo que tiene detrás (sólo el núcleo pasa un poco del umbral del glow).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.92, 0.55, 1.0);
uniform vec4 tip : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float energy = 1.0;
// Desfase de cada lengua para que no se muevan a la vez.
uniform float phase = 0.0;
// La malla es un cono de alto 1 centrado (Y de -0,5 a 0,5).

varying float h;

void vertex() {
	h = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	float t = TIME * 6.0 + phase;
	// La punta se mece y se estira; la base queda quieta.
	float sway = h * h;
	VERTEX.x += sin(t + VERTEX.y * 3.0) * 0.09 * sway + sin(t * 1.7 + phase) * 0.04 * sway;
	VERTEX.z += cos(t * 0.8 + VERTEX.y * 2.0) * 0.07 * sway;
	VERTEX.y = (VERTEX.y + 0.5) * (1.0 + 0.14 * sin(t * 1.3) + 0.06 * sin(t * 3.1 + phase)) - 0.5;
	// Se estrecha un poco al subir y "respira".
	VERTEX.xz *= 1.0 - 0.15 * h + 0.05 * sin(t * 2.2);
}

void fragment() {
	vec3 color = mix(core.rgb, tip.rgb, smoothstep(0.1, 0.85, h));
	// Lenguas que suben: bandas suaves que recorren la llama.
	float lick = 0.85 + 0.15 * sin(h * 14.0 - TIME * 9.0 + phase * 2.0);
	ALBEDO = color * lick * energy;
	ALPHA = clamp((1.0 - smoothstep(0.7, 1.0, h)) * mix(core.a, tip.a, h) * energy, 0.0, 1.0);
}
