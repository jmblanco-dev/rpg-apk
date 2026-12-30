// Velo de un portal de viaje (v0.99.16): un remolino del color de la región dentro del arco
// y su resplandor en el suelo, en una sola malla. COLOR.r dice qué parte es (0 velo, 1
// suelo) y COLOR.g cuánto falta para el borde (0 centro, 1 borde). Apagado (`power` 0) es
// una bruma gris quieta. Mezcla normal: sobre la hierba clara el aditivo se lavaba.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.5, 1.0);
uniform float power = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x + 0.00001);
	float edge = COLOR.g;
	float spin = TIME * power;
	// Dos brazos de espiral que giran hacia dentro y un rizo más fino en contra.
	float arms = 0.5 + 0.5 * sin(turn * 2.0 + r * 6.5 - spin * 1.7);
	float curl = 0.5 + 0.5 * sin(turn * 5.0 - r * 10.0 + spin * 2.6);
	float bands = smoothstep(0.35, 0.8, arms) * 0.75 + smoothstep(0.6, 0.95, curl) * 0.25;
	float core = 1.0 - smoothstep(0.0, 0.55, r);
	vec3 deep = tint.rgb * vec3(0.34, 0.3, 0.5);
	vec3 lit = mix(deep, tint.rgb, 0.35 + bands * 0.65);
	lit = mix(lit, mix(tint.rgb, vec3(1.0), 0.7), clamp(core * 0.8 + smoothstep(0.86, 1.0, edge) * 0.6, 0.0, 1.0));
	vec3 dull = vec3(0.3, 0.28, 0.4) + 0.06 * bands;
	vec3 veil = mix(dull, lit, power);
	float veil_alpha = mix(0.5, 0.94, power);
	// Suelo: un charco de luz que se apaga hacia fuera y late despacio.
	float pool = (1.0 - edge) * (1.0 - edge) * (0.5 + 0.08 * sin(TIME * 2.0)) * power;
	ALBEDO = mix(veil, mix(tint.rgb, vec3(1.0), 0.35), COLOR.r);
	ALPHA = mix(veil_alpha, pool, COLOR.r) * tint.a;
}
