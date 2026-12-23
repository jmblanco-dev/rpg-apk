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
		base = mix(base, dyed, dye.a * (1.0 - skin));
	}
	vec3 glow = emission.rgb * emission_energy;
	if (penumbra > 0.0) {
		base = apply_penumbra(base, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, glow);
	}
	ALBEDO = base;
	ROUGHNESS = 1.0;
	SPECULAR = 0.5;
	EMISSION = glow;
}
