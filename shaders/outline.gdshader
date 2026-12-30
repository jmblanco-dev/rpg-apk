// Contorno por "casco invertido" con grosor constante en pantalla.
// Se usa como next_pass. La dirección de extrusión es la posición local
// normalizada (las primitivas están centradas en el origen): así las aristas
// duras (cajas, tapas de cilindros) no abren grietas en el contorno.
// Las mallas con esqueleto no están centradas: usan la normal (use_normal).
// Las piezas fundidas (ModelMerger, v0.99.1) guardan en la tangente la dirección que tenía
// cada pieza suelta (use_tangent): el esqueleto la gira con su hueso.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;

uniform vec4 color : source_color = vec4(0.13, 0.08, 0.1, 1.0);
// Grosor en píxeles para una pantalla de 720 px de alto (escala con la resolución).
uniform float width = 3.0;
uniform bool use_normal = false;
uniform bool use_tangent = false;
// Lotes de decorado fundidos (MeshBatcher.bake_cell, v1.0): la dirección va en CUSTOM0.
// La tangente no sirve ahí: Godot la guarda perpendicular a la normal.
uniform bool use_custom = false;
// Modelo entero en una malla (toon_pieces, v1.0.1): UV2.y dice qué piezas llevan contorno.
// Ahí la dirección va en CUSTOM0 medida desde la normal y la tangente del vértice, que son
// las que gira el esqueleto (CUSTOM0 no lo gira nadie).
uniform bool by_piece = false;

#include "res://shaders/wind.gdshaderinc"

void vertex() {
	// La dirección del contorno se toma antes del viento (la forma no cambia, sólo se desplaza).
	vec3 direction = use_custom ? CUSTOM0.xyz : (use_tangent ? TANGENT : ((use_normal || length(VERTEX) < 0.0001) ? NORMAL : normalize(VERTEX)));
	if (by_piece) {
		direction = NORMAL * CUSTOM0.x + TANGENT * CUSTOM0.y + BINORMAL * CUSTOM0.z;
	}
	if (sway > 0.0) {
		VERTEX += wind_offset(VERTEX, MODEL_MATRIX, TIME);
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 view_direction = mat3(MODELVIEW_MATRIX) * direction;
	vec2 offset = (PROJECTION_MATRIX * vec4(view_direction, 0.0)).xy;
	float len = length(offset);
	if (len > 0.00001) {
		offset /= len;
	}
	offset.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	clip.xy += offset * (width / 360.0) * clip.w;
	// La pieza sin contorno se junta en un punto fuera de la pantalla: no dibuja nada.
	bool bare = (by_piece && UV2.y < 0.5) || (use_custom && dot(CUSTOM0.xyz, CUSTOM0.xyz) < 0.0001);
	POSITION = bare ? vec4(2.0, 2.0, 2.0, 1.0) : clip;
}

void fragment() {
	// El contorno se quita entero en la zona: tramado dejaba puntos oscuros.
	if (cutaway.w > 0.0 && cutaway_amount(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX) > 0.02) {
		discard;
	}
	ALBEDO = color.rgb;
}
