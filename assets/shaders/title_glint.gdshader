shader_type canvas_item;
// Destello que recorre las letras del título: sólo ilumina donde hay letra
// (usa el alfa del propio texto), con un núcleo blanco y un halo dorado.

uniform float sweep = -1000.0;   // posición del destello (x local, en píxeles)
uniform float core = 26.0;       // ancho del núcleo
uniform float halo = 90.0;       // ancho del halo
uniform float slant = 0.45;      // inclinación (x desplazada por y)
uniform vec4 halo_color : source_color = vec4(1.0, 0.86, 0.45, 1.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float d = local_pos.x + local_pos.y * slant - sweep;
	float c = exp(-(d * d) / (core * core));
	float h = exp(-(d * d) / (halo * halo));
	vec3 tint = mix(halo_color.rgb, vec3(1.0), c);
	COLOR = vec4(tint, COLOR.a * clamp(c * 0.95 + h * 0.4, 0.0, 1.0));
}
