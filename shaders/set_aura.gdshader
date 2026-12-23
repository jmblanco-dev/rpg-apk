// Aura de un conjunto avanzado completo (HeroModel._add_aura): anillo de luz en el suelo
// con cuatro arcos que giran despacio y un latido. Aditivo y sin sombras: una llamada.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.5, 1.0);

void fragment() {
	vec2 p = UV - vec2(0.5);
	float d = length(p) * 2.0;
	float angle = atan(p.y, p.x + 0.00001);
	float pulse = 0.75 + 0.25 * sin(TIME * 2.4);
	// Anillo fino exterior y uno más tenue por dentro que gira al revés.
	float outer = smoothstep(0.80, 0.86, d) * (1.0 - smoothstep(0.92, 0.98, d));
	float arcs = smoothstep(0.1, 0.5, sin(angle * 4.0 + TIME * 0.9));
	float inner = smoothstep(0.52, 0.56, d) * (1.0 - smoothstep(0.60, 0.64, d)) * smoothstep(0.2, 0.7, sin(angle * 3.0 - TIME * 1.3));
	float haze = (1.0 - smoothstep(0.0, 0.9, d)) * 0.12;
	float alpha = (outer * (0.35 + 0.65 * arcs) + inner * 0.6 + haze) * pulse;
	ALBEDO = tint.rgb * alpha * 0.9;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
