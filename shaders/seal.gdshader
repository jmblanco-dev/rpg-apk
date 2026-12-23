// Sello en el suelo (Salto del Juicio): anillo doble, runas en guiones que giran,
// rayos y una cruz en el centro, con borde de tinta. Color y apagado por instancia.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.3, 1.0);
instance uniform float intensity = 1.0;
instance uniform float spin = 0.0;

float band(float x, float center, float width) {
	return smoothstep(width, width * 0.4, abs(x - center));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y, p.x + 0.00001);
	// Anillos.
	float rings = band(r, 0.93, 0.035) + band(r, 0.74, 0.02);
	// Runas: guiones entre los anillos que giran.
	float dash = step(0.45, fract((ang + spin) / 6.2831853 * 24.0));
	float runes = band(r, 0.835, 0.03) * dash;
	// Rayos cortos hacia dentro, girando al revés.
	float ray_ang = fract((ang - spin * 0.6) / 6.2831853 * 8.0);
	float rays = smoothstep(0.06, 0.0, abs(ray_ang - 0.5) * (1.0 + r)) * smoothstep(0.25, 0.4, r) * smoothstep(0.7, 0.6, r);
	// Cruz del centro.
	float cross_shape = (smoothstep(0.05, 0.03, abs(p.x)) + smoothstep(0.05, 0.03, abs(p.y))) * smoothstep(0.32, 0.22, r);
	float glow = smoothstep(0.35, 0.0, r) * 0.35;
	float shape = clamp(rings + runes + rays + cross_shape, 0.0, 1.0);
	// Tinta: un halo oscuro fino alrededor del borde exterior.
	float ink = band(r, 0.975, 0.02);
	vec3 color = mix(tint.rgb, vec3(1.0, 0.98, 0.85), shape * 0.35);
	color = mix(color, vec3(0.16, 0.1, 0.2), ink * (1.0 - shape));
	ALBEDO = color;
	ALPHA = clamp(max(shape, glow) + ink * 0.5, 0.0, 1.0) * tint.a * intensity;
}
