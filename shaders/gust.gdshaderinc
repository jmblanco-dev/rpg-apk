// Ráfagas (v1.0.1): frentes de viento que cruzan el mapa (unos 60 m entre uno y otro, a
// 6 m/s). Los comparten la vegetación (wind.gdshaderinc) y el suelo, que se aclara un poco
// al pasar: hierba, copas y pradera se mueven con el mismo soplo. 0 = calma, 1 = racha.
float wind_gust(vec2 p, float time) {
	float along = dot(p, vec2(0.928, 0.371));
	float across = dot(p, vec2(-0.371, 0.928));
	return smoothstep(0.15, 1.0, sin(along * 0.105 + sin(across * 0.13) * 0.8 - time * 0.63));
}
