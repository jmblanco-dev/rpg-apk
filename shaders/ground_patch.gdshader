// Mancha sobre el suelo con el borde roto y fundido (v1.0.1): charcos y ceniza. Antes eran
// polígonos opacos y se leían como pegatinas. Dos triángulos por mancha
// (PropFactory.ground_patch); la forma sale del sitio donde está, así ninguna se repite.
shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix;

// 0 = ceniza, 1 = charco.
uniform float wet = 0.0;
// La espuma del agua: el canal verde son manchas suaves.
uniform sampler2D foam_tex : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform vec3 inner : source_color = vec3(0.7, 0.69, 0.66);
uniform vec3 outer : source_color = vec3(0.5, 0.52, 0.44);

#include "res://shaders/toon_light.gdshaderinc"
#include "res://shaders/penumbra.gdshaderinc"

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec4 broad = texture(foam_tex, p * 0.16);
	vec4 fine = texture(foam_tex, p * 0.47 + vec2(0.37, 0.11));
	// 0 en el centro, 1 en el borde medio de la mancha (a 1 m con escala 1).
	float d = length(UV * 2.0 - 1.0) * 1.35 + (broad.g - 0.5) * mix(0.5, 0.3, wet) + (fine.g - 0.5) * mix(0.22, 0.06, wet);
	vec3 color;
	float alpha;
	if (wet > 0.5) {
		// Barro mojado alrededor; dentro, agua quieta con los tonos del río, más turbia.
		float water = 1.0 - smoothstep(0.78, 0.82, d);
		vec3 mud = outer * mix(1.0, 0.8, smoothstep(1.05, 0.85, d));
		vec3 pool = mix(inner * vec3(1.5, 1.45, 1.25), inner, 1.0 - smoothstep(0.3, 0.8, d));
		// Reflejo del cielo: dos capas que se cruzan despacio.
		float sky = texture(foam_tex, p * 0.21 + vec2(TIME * 0.012, TIME * 0.008)).g * 0.55
			+ texture(foam_tex, p * 0.33 - vec2(TIME * 0.01, TIME * 0.014)).g * 0.55;
		pool = mix(pool, vec3(0.55, 0.74, 0.82), smoothstep(0.58, 0.8, sky) * 0.5);
		// Filo de luz a trozos donde el agua toca el barro.
		float lip = smoothstep(0.7, 0.75, d) * water * smoothstep(0.4, 0.62, fine.g + broad.r * 0.2);
		pool = mix(pool, vec3(0.62, 0.8, 0.84), lip * 0.55);
		color = mix(mud, pool, water);
		alpha = max(water * 0.95, (1.0 - smoothstep(0.88, 1.12, d)) * 0.75);
	} else {
		// Ceniza: clara y espesa en el centro; al borde se queda en motas entre la hierba.
		float thick = 1.0 - smoothstep(0.35, 1.05, d);
		color = mix(outer, inner, smoothstep(0.2, 0.8, thick + (fine.g - 0.5) * 0.5));
		alpha = smoothstep(0.12, 0.62, thick + (fine.g - 0.5) * 0.7) * 0.88;
	}
	color *= COLOR.rgb;
	if (penumbra > 0.0) {
		vec3 glow = vec3(0.0);
		color = apply_penumbra(color, world_position, glow);
		EMISSION = glow;
	}
	ALBEDO = color;
	// Nada en el canto del cuadrado.
	ALPHA = clamp(alpha, 0.0, 1.0) * (1.0 - smoothstep(0.92, 1.0, max(abs(UV.x * 2.0 - 1.0), abs(UV.y * 2.0 - 1.0))));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
