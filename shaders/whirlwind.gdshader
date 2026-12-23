// Remolino: franjas de viento que giran. Con `ground` dibuja la versión plana del
// suelo (arcos en espiral y un borde); sin ella, la pared de un cilindro abierto
// (UV.x alrededor, UV.y de arriba abajo). Color e intensidad por instancia:
// todas las instancias comparten material.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.5, 1.0);
instance uniform float intensity = 1.0;
instance uniform float speed = 1.6;
uniform float streaks = 5.0;
uniform float twist = 0.6;
uniform bool ground = false;

void fragment() {
	float a;
	float core = 0.0;
	float ink = 0.0;
	if (ground) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(p.y, p.x + 0.00001) / 6.2831853 + 0.5;
		float band = fract(ang * streaks - TIME * speed + r * twist);
		float arc = smoothstep(0.0, 0.04, band) * smoothstep(0.3, 0.06, band);
		float ring = smoothstep(0.35, 0.65, r) * (1.0 - smoothstep(0.86, 0.93, r));
		float rim = smoothstep(0.91, 0.95, r) * (1.0 - smoothstep(0.97, 1.0, r));
		a = arc * ring * 0.85 + rim * 0.9;
		core = smoothstep(0.0, 0.02, band) * smoothstep(0.1, 0.02, band) * ring;
		ink = smoothstep(0.955, 0.985, band) * ring;
	} else {
		float band = fract(UV.x * streaks - TIME * speed + UV.y * twist);
		float streak = smoothstep(0.0, 0.04, band) * smoothstep(0.3, 0.05, band);
		float edge = pow(max(sin(UV.y * 3.14159), 0.0), 1.2);
		a = streak * edge;
		core = smoothstep(0.0, 0.02, band) * smoothstep(0.1, 0.02, band) * edge;
		ink = smoothstep(0.955, 0.985, band) * edge;
	}
	// Borde de ataque casi blanco y el resto del color del arma.
	// y una línea de tinta justo delante, como el contorno del resto del juego.
	vec3 color = mix(tint.rgb, vec3(1.0), core * 0.75);
	color = mix(color, vec3(0.16, 0.1, 0.2), ink);
	ALBEDO = color;
	ALPHA = clamp(max(a, ink * 0.55) * tint.a * intensity, 0.0, 1.0);
}
