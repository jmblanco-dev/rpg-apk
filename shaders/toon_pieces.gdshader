// Toon de un modelo entero en una sola malla (ModelMerger.whole, v1.0.1): lo mismo que
// toon.gdshader con el color en el vértice, pero cada pieza trae sus valores:
//   UV  = (borde de luz, brillo)
//   CUSTOM1 = color de la emisión (puede no ser el de la pieza: la hoja brilla con su calidad)
//   UV2 = (energía de emisión; negativa = color plano sin luz, 1 si lleva contorno)
// Así un enemigo son dos llamadas (cuerpo y contorno) y no una por cada tipo de pieza.
shader_type spatial;
render_mode cull_back;

varying flat vec2 piece_light;
varying flat float piece_energy;
varying flat vec3 piece_glow;

#define RIM_VALUE piece_light.x
#define GLOSS_VALUE piece_light.y
#include "res://shaders/toon_light.gdshaderinc"

void vertex() {
	piece_light = UV;
	piece_energy = UV2.x;
	piece_glow = CUSTOM1.rgb;
}

// El color de vértice llega en sRGB; en compatibilidad (OpenGL), ya en lineal (toon.gdshader).
vec3 srgb_to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return mix(pow(max((c + 0.055) / 1.055, vec3(0.0)), vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
}

void fragment() {
	vec3 base = srgb_to_linear(COLOR.rgb);
	bool plain = piece_energy < 0.0;
	ALBEDO = plain ? vec3(0.0) : base;
	EMISSION = plain ? base : srgb_to_linear(piece_glow) * piece_energy;
	ROUGHNESS = 1.0;
	SPECULAR = plain ? 0.0 : 0.5;
}
