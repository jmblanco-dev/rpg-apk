// Columna de luz (v1.0.1): Juicio, subir de nivel y cofres raros. Un cilindro sin tapas que
// se deshace hacia arriba, con el centro claro y el borde del color del efecto.
// La altura sale del propio vértice (malla de 1 m centrada), no de la textura.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_mix;

instance uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.4, 1.0);
instance uniform float strength = 1.0;

varying float height;
varying float turn;

void vertex() {
	height = VERTEX.y + 0.5;
	turn = atan(VERTEX.z, VERTEX.x + 0.00001);
}

void fragment() {
	// 1 en el centro de la columna vista desde la cámara, 0 en el borde.
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))) * 1.35, 0.0, 1.0);
	// Hebras que suben: la columna no es un tubo liso.
	float strands = 0.5 + 0.5 * sin(turn * 9.0 + sin(height * 5.0 - TIME * 14.0) * 0.8);
	float top = 1.0 - smoothstep(0.1 + strands * 0.18, 0.62 + strands * 0.38, height);
	float core = smoothstep(0.55, 0.98, facing);
	ALBEDO = mix(tint.rgb * vec3(1.0, 0.9, 0.7), mix(tint.rgb, vec3(1.0), 0.75), core);
	ALPHA = clamp(top * smoothstep(0.0, 0.45, facing) * mix(0.55, 0.85, core) * strength, 0.0, 1.0);
}
