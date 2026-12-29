// Iluminación "cel" compartida por personajes, decorado y suelo:
// banda suave luz/sombra, sombra tintada (fría), degradado leve en la zona
// iluminada, borde de luz (rim) y brillo especular opcional (gelatina, metal).

// Quien traiga estos dos valores por pieza (toon_pieces, v1.0.1) define las macros antes.
#ifndef RIM_VALUE
uniform float rim = 0.25;
uniform float gloss = 0.0;
#define RIM_VALUE rim
#define GLOSS_VALUE gloss
#endif
uniform float band_softness = 0.12;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.5, 0.9, 1.0);

// Luces puntuales (fogatas, cofres, portales…), v0.61.0: todo lo que aportan se apaga con
// su distancia (antes el tinte de sombra y el borde de luz se sumaban también fuera de su
// alcance, y en el renderizador de móvil una luz alcanza al objeto entero) y se quedan en
// el 70 %: sobre el camino claro quemaban la imagen de blanco y amarillo.
const float POINT_LIGHT_SCALE = 0.7;
// En el renderizador de compatibilidad (OpenGL: los móviles sin Vulkan) las luces con
// sombra (el sol) se suman en sRGB y no en lineal: lo claro al sol (caminos, piedra) salía
// casi blanco. Ahí el sol aporta menos para verse como en Vulkan (v0.61.0).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float SUN_SCALE = 0.6;
#else
const float SUN_SCALE = 1.0;
#endif

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float reach = LIGHT_IS_DIRECTIONAL ? SUN_SCALE : ATTENUATION * POINT_LIGHT_SCALE;
	float lit = smoothstep(-0.04, band_softness, ndl) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : 1.0);
	float gradient = mix(0.72, 1.0, clamp(ndl * 1.4, 0.0, 1.0));
	vec3 light_color = LIGHT_COLOR / PI * reach;
	DIFFUSE_LIGHT += light_color * (lit * gradient + (1.0 - lit) * shadow_tint.rgb * 0.18);
	float fresnel = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_mask = smoothstep(0.6, 0.72, fresnel) * RIM_VALUE * (0.25 + 0.75 * lit);
	SPECULAR_LIGHT += light_color * rim_mask * 0.55;
	if (GLOSS_VALUE > 0.0) {
		float spec = pow(max(dot(NORMAL, normalize(LIGHT + VIEW + vec3(0.0, 0.0001, 0.0))), 0.0), 28.0);
		SPECULAR_LIGHT += light_color * smoothstep(0.45, 0.52, spec) * GLOSS_VALUE * lit;
	}
}
