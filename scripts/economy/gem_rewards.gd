class_name GemRewards
extends RefCounted
## Las gemas sólo se ganan jugando (docs/EQUIPMENT.md §8), nunca se compran.
## Por ahora salen de dos fuentes, cada recompensa una sola vez por personaje:
## - Logros (de momento: vencer por primera vez a cada jefe).
## - Secretos descubiertos en el mundo (SecretSpot).
## Se añadirán más logros y fuentes más adelante: basta con sumarlos aquí.
## Las ya cobradas se guardan en profile.gem_awards {id: true}.

## Logros: id → [nombre, gemas].
const ACHIEVEMENTS := {
	&"boss_slime_king": ["Derrota al Rey Limo", 20],
	&"boss_ash_stag": ["Derrota al Ciervo de Ceniza", 30],
}
## Secretos: id → [nombre, gemas].
const SECRETS := {
	&"arena_rocks": ["Brillo entre las rocas", 10],
	&"arena_pillar": ["Tras el pilar caído", 10],
	&"arena_corner": ["Rincón olvidado", 10],
}


static func boss_achievement(boss_id: StringName) -> StringName:
	return StringName("boss_%s" % boss_id)


static func has_claimed(progression: CharacterProgression, id: StringName) -> bool:
	return progression.profile.gem_awards.has(String(id))


## Da las gemas de un logro o secreto la primera vez. Devuelve las gemas dadas (0 si ya
## se había cobrado o no existe).
static func claim(progression: CharacterProgression, id: StringName) -> int:
	var entry: Array = ACHIEVEMENTS.get(id, SECRETS.get(id, []))
	if entry.is_empty() or has_claimed(progression, id):
		return 0
	progression.profile.gem_awards[String(id)] = true
	progression.wallet.add_gems(int(entry[1]))
	return int(entry[1])


static func display_name(id: StringName) -> String:
	var entry: Array = ACHIEVEMENTS.get(id, SECRETS.get(id, []))
	return entry[0] if not entry.is_empty() else String(id)
