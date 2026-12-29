// Cúpula del muro de escudo (v1.0.1): sólo se ve el borde, con un filo de tinta por fuera;
// el centro queda limpio para no tapar al héroe ni al enemigo (antes, un casquete liso y
// lila de contorno poligonal). Color e intensidad por instancia: un material para todas.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(0.45, 0.75, 1.0, 1.0);
instance uniform float strength = 1.0;

const vec3 INK = vec3(0.012, 0.016, 0.06);

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(0.45, 0.8, edge);
	float line = smoothstep(0.84, 0.88, edge);
	// Una banda clara que baja por la cúpula al plantarla.
	float band = smoothstep(0.12, 0.0, abs(UV.y - (1.0 - strength) * 0.6)) * 0.35;
	vec3 color = mix(tint.rgb, vec3(0.93, 0.98, 1.0), smoothstep(0.68, 0.8, edge));
	ALBEDO = mix(color, INK, line);
	ALPHA = clamp(max(rim * 0.8, band) + 0.05, 0.0, 1.0) * clamp(strength, 0.0, 1.0) * tint.a;
}
