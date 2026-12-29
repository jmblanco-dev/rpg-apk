shader_type spatial;
// Silueta del héroe (v1.0): sólo se pinta donde algo lo tapa (copas, tejados, rocas).
// `depth_test_inverted`: el fragmento pasa sólo si ya hay algo más cerca de la cámara.
// Sustituye al «ver a través» de v0.96.0, que abría un agujero tramado en el decorado.
render_mode unshaded, depth_draw_never, depth_test_inverted, cull_back, blend_mix, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.78, 0.94, 1.0, 0.5);
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 0.9);
// Metros que se adelanta hacia la cámara: lo que tapa a menos de esto (el propio cuerpo,
// la hierba a sus pies) no cuenta. v1.0.1: 2,2 (era 1,3): al inclinarse para golpear, las
// botas quedan a unos 2 m de la capucha y se pintaban de blanco a través de ella.
uniform float lead = 2.2;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.z += lead;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = mix(tint.rgb, rim_color.rgb, rim);
	ALPHA = mix(tint.a, rim_color.a, rim);
}
