// Suelo de la arena. Los colores se calculan por píxel a partir de una
// máscara horneada por ArenaBuilder (R = camino, G = variación de hierba,
// B = manchas de hierba oscura, A = zona exterior). Los umbrales sobre la
// máscara interpolada dan bordes de camino nítidos y redondeados.
shader_type spatial;
render_mode cull_back;

uniform sampler2D mask : filter_linear, repeat_disable;
// Con el mapa por trozos (bosque de la región 1, v0.52.0) no hay una máscara para todo el
// mapa: cada trozo lleva los mismos cuatro canales en el color de sus vértices.
uniform bool vertex_mask = false;
// xy = esquina mínima (x, z) en el mundo; zw = tamaño.
uniform vec4 bounds = vec4(-44.0, -44.0, 88.0, 88.0);

uniform vec4 grass_light : source_color = vec4(0.6, 0.84, 0.32, 1.0);
uniform vec4 grass_base : source_color = vec4(0.5, 0.77, 0.29, 1.0);
uniform vec4 grass_patch : source_color = vec4(0.4, 0.68, 0.26, 1.0);
uniform vec4 grass_outer : source_color = vec4(0.3, 0.55, 0.27, 1.0);
uniform vec4 sand : source_color = vec4(0.98, 0.83, 0.58, 1.0);
uniform vec4 sand_center : source_color = vec4(1.0, 0.88, 0.66, 1.0);
uniform vec4 sand_edge : source_color = vec4(0.86, 0.7, 0.45, 1.0);

#include "res://shaders/toon_light.gdshaderinc"
#include "res://shaders/penumbra.gdshaderinc"

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (world_position.xz - bounds.xy) / bounds.zw;
	vec4 m = vertex_mask ? COLOR : texture(mask, uv);
	vec3 grass = mix(grass_base.rgb, grass_light.rgb, smoothstep(0.35, 0.75, m.g));
	grass = mix(grass, grass_patch.rgb, smoothstep(0.56, 0.6, m.b) * 0.9);
	grass = mix(grass, grass_outer.rgb, m.a);
	// Camino: borde algo más oscuro (sombra del escalón) y centro más claro.
	float edge = smoothstep(0.42, 0.46, m.r);
	float inner = smoothstep(0.5, 0.56, m.r);
	vec3 path_color = mix(sand.rgb, sand_center.rgb, smoothstep(0.75, 1.0, m.r));
	vec3 color = mix(grass, sand_edge.rgb, edge);
	color = mix(color, path_color, inner);
	if (penumbra > 0.0) {
		vec3 glow = vec3(0.0);
		float dim;
		color = apply_penumbra_dim(color, world_position, glow, dim);
		// En gris, hierba y camino tenían casi la misma luz y el camino se perdía:
		// la hierba se oscurece, el borde del camino se marca y el centro guarda
		// algo de su tono cálido (v0.50.2).
		color *= mix(1.0, 0.8, dim * (1.0 - edge));
		color = mix(color, color * 0.62, dim * edge * (1.0 - inner));
		color = mix(color, path_color * 0.92, dim * inner * 0.32);
		EMISSION = glow;
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
