// Material estilizado principal. El color puede venir del uniforme, del
// vértice o de la instancia del MultiMesh (use_vertex_color) o de una textura.
shader_type spatial;
render_mode cull_back;

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
// Paleta en textura (personajes KayKit): se multiplica por `albedo`.
uniform bool use_texture = false;
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
// Tinte de una prenda (Wardrobe): recolorea la textura conservando sus luces y
// sombras; alfa = intensidad. La piel no se tiñe.
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// Ribete de una prenda de conjunto: las zonas de acento de la textura (cuero, correas,
// cinturones, capas rojas y el azul del explorador) toman este color en vez del tinte, así
// la prenda queda a dos tonos. alfa = intensidad (0 = sin ribete). `trim_glow` lo hace brillar con un latido
// (sólo los conjuntos avanzados).
uniform vec4 trim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float trim_glow = 0.0;
// Tinte «de color exacto»: la luminancia de la textura que toma justo el color del tinte
// (la de la tela principal del personaje, Wardrobe.DYE_REFERENCE). Con 0, el tinte conserva
// la luz de la textura (un tinte claro sobre una tela oscura queda oscuro: lo de siempre).
uniform float dye_ref = 0.0;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

#include "res://shaders/toon_light.gdshaderinc"
#include "res://shaders/penumbra.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

void vertex() {
	if (sway > 0.0) {
		VERTEX += wind_offset(VERTEX, MODEL_MATRIX, TIME);
	}
}

// El color de vértice/instancia llega en sRGB; la iluminación trabaja en lineal. En el
// renderizador de compatibilidad (OpenGL: los móviles sin Vulkan) ya llega en lineal:
// convertirlo otra vez dejaba casi negro todo lo pintado por vértice (v0.61.0).
vec3 srgb_to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return mix(pow(max((c + 0.055) / 1.055, vec3(0.0)), vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
}

void fragment() {
	if (cutaway.w > 0.0 && cut_away(cutaway_amount(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX), FRAGCOORD.xy)) {
		discard;
	}
	vec3 base = albedo.rgb;
	float trim_mask = 0.0;
	if (use_vertex_color) {
		base *= srgb_to_linear(COLOR.rgb);
	}
	if (use_texture) {
		base *= texture(albedo_texture, UV).rgb;
	}
	if (dye.a > 0.0) {
		// Piel de KayKit (en lineal): clara, cálida y con poco azul.
		float r = max(base.r, 0.001);
		float skin = step(0.6, base.r) * step(0.4, base.g / r) * step(base.g / r, 0.8)
			* step(0.22, base.b / r) * step(base.b / r, 0.62);
		float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
		float dye_lum = max(dot(dye.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.02);
		vec3 dyed = dye.rgb * clamp(lum / dye_lum, 0.0, 1.6);
		if (dye_ref > 0.0) {
			dyed = dye.rgb * clamp(pow(max(lum / dye_ref, 0.0), 0.6), 0.4, 1.35);
		}
		float edge = 0.0;
		if (trim.a > 0.0) {
			// Cuero y telas cálidas de KayKit (en lineal): mucho rojo, poco verde y menos azul.
			float warm = step(0.05, base.r) * step(base.g / r, 0.42) * step(base.b / r, 0.36);
			// Y el azul puro del explorador (pañuelo, capa): su única tela de acento.
			float cold = step(6.0, base.b / r) * step(1.4, base.b / max(base.g, 0.001));
			edge = (1.0 - skin) * max(warm, cold);
			float trim_lum = max(dot(trim.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.02);
			// El cuero es oscuro: se aclara para que el ribete se lea sobre el tinte.
			vec3 trimmed = trim.rgb * clamp(lum * 2.2 / trim_lum, 0.55, 1.25);
			dyed = mix(dyed, trimmed, edge * trim.a);
			trim_mask = edge;
		}
		base = mix(base, dyed, max(dye.a, edge * trim.a) * (1.0 - skin));
	}
	vec3 glow = emission.rgb * emission_energy;
	if (trim_glow > 0.0) {
		glow += trim.rgb * trim_mask * trim_glow * (0.7 + 0.3 * sin(TIME * 2.4));
	}
	if (penumbra > 0.0) {
		base = apply_penumbra(base, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, glow);
	}
	ALBEDO = base;
	ROUGHNESS = 1.0;
	SPECULAR = 0.5;
	EMISSION = glow;
}
