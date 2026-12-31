class_name GemRewards
extends RefCounted
## Las gemas sólo se ganan jugando (docs/EQUIPMENT.md §8), nunca se compran.
## Salen de dos fuentes, cada recompensa una sola vez por personaje:
## - Logros: jefes, y los de la región 1 (docs/REGION1.md): historia secundaria, todas
##   las esquirlas, los tres puzzles del templo, la cascada, las fogatas y cada esquirla.
## - Secretos descubiertos en el mundo (SecretSpot).
## Algunos logros dan además un título (TITLES), que se elige en el códice.
## Se añadirán más logros y fuentes más adelante: basta con sumarlos aquí.
## Las ya cobradas se guardan en profile.gem_awards {id: true}.
##
## Decisión (prompt 5): las gemas son la moneda premium y sólo salen de fuentes raras
## (logros, esquirlas y secretos, cada una una vez). Nunca de enemigos normales, cofres
## del mundo ni misiones corrientes, y en cantidades moderadas: la región 1 da 230 y los
## secretos de la arena 30 (los cofres de la tienda cuestan 10 / 30 / 80).
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): misiones diarias como tercera fuente
## (pocas, gemas moderadas). Irían aquí como otra tabla, cobradas una vez por día.

## Logros: id → [nombre, gemas].
const ACHIEVEMENTS := {
	&"boss_slime_king": ["Derrota al Rey Limo", 20],
	&"boss_ash_stag": ["Derrota al Ciervo de Ceniza", 30],
	# v0.82.0: el Draco semanal del Bosque. Sólo su título (la región ya está en su tope de
	# gemas); su premio son las escamas de cada semana (WeeklyBoss).
	&"boss_sylvaryn": ["Calma a Sylvaryn, el Draco de Musgo", 0],
	&"r1_figs": ["Restaura las tres higueras sagradas", 30],
	# v1.2: el Espejo del Alba (DawnMirror): premios al encajar 4, 8 y 12 esquirlas.
	&"r1_mirror_4": ["Encaja cuatro esquirlas en el Espejo del Alba", 20],
	&"r1_mirror_8": ["Encaja ocho esquirlas en el Espejo del Alba", 30],
	# v1.2: santuarios de reto (Shrines). Los tres dan un título.
	&"r1_shrine_time": ["Supera el Santuario del tiempo", 5],
	&"r1_shrine_poise": ["Supera el Santuario del temple", 5],
	&"r1_shrine_path": ["Supera el Santuario de la senda", 5],
	&"r1_shrines": ["Supera los tres santuarios del bosque", 0],
	# v1.2: mazmorras pequeñas. Dan cofre épico y título, no gemas.
	&"r1_mill": ["Acalla la muela del Molino hundido", 0],
	&"r1_barrow": ["Vence al Centinela del Túmulo de ceniza", 0],
	&"r1_all_shards": ["Recompón el Espejo del Alba con las 12 esquirlas", 60],
	&"r1_temple_puzzles": ["Resuelve los tres enigmas del templo", 25],
	&"r1_sluice": ["Haz girar el molino de la cascada", 10],
	&"r1_explorer": ["Enciende todas las fogatas del bosque", 15],
	# v0.60.0: la Prueba de la Penumbra (SideQuests), lo más difícil de la región. Sólo da
	# su título: las gemas de la región ya están en su tope (no llegan a diez cofres mágicos).
	&"r1_dusk_trial": ["Supera la Prueba de la Penumbra", 0],
	# v0.77.0: metas del Diario del bosque (RegionCompletion.MILESTONES). Sin gemas (la
	# región ya está en su tope): oro, equipo, el mapa de cofres y un título.
	&"r1_diary_50": ["Descubre la mitad del bosque", 0],
	&"r1_diary_75": ["Descubre tres cuartos del bosque", 0],
	&"r1_diary_100": ["Descubre todo el bosque", 0],
	# v1.6: la Torre de la Marea (TideTower.TITLE_FLOORS). Sólo dan título.
	&"tide_10": ["Supera 10 pisos de la Torre de la Marea en una subida", 0],
	&"tide_25": ["Supera 25 pisos de la Torre de la Marea en una subida", 0],
	&"tide_50": ["Supera 50 pisos de la Torre de la Marea en una subida", 0],
}
## Cada esquirla de la región 1 es un logro pequeño («Esquirla: …», RegionOne.SHARD_GEMS).
const SHARD_PREFIX := "Esquirla: "
## Logro → título que da (docs/REGION1.md: se elige en el códice).
const TITLES := {
	&"boss_ash_stag": "Guardián del Bosque",
	&"r1_figs": "Amigo de las higueras",
	&"r1_all_shards": "Quien recompuso el alba",
	&"r1_shrines": "Peregrino de los santuarios",
	&"r1_mill": "Molinero del agua honda",
	&"r1_barrow": "Portador de la llama",
	&"r1_temple_puzzles": "Descifrador",
	&"r1_explorer": "Caminante del bosque",
	&"r1_dusk_trial": "Vencedor de la Penumbra",
	&"r1_diary_100": "Corazón del bosque",
	&"boss_sylvaryn": "Domador de musgo",
	&"tide_10": "Rompeolas",
	&"tide_25": "Quien remonta la Marea",
	&"tide_50": "Señor de la Marea",
}
## v1.0: forma femenina de los títulos que cambian (los demás valen para todos).
const TITLES_FEMALE := {
	&"boss_ash_stag": "Guardiana del Bosque",
	&"r1_figs": "Amiga de las higueras",
	&"r1_temple_puzzles": "Descifradora",
	&"r1_shrines": "Peregrina de los santuarios",
	&"r1_mill": "Molinera del agua honda",
	&"r1_barrow": "Portadora de la llama",
	&"r1_dusk_trial": "Vencedora de la Penumbra",
	&"boss_sylvaryn": "Domadora de musgo",
	&"tide_50": "Señora de la Marea",
}


## El título de un logro con la forma que toca al héroe («» si el logro no da título).
static func title_text(id: StringName, progression: CharacterProgression = null) -> String:
	if progression and progression.profile.sex == CharacterProfile.Sex.FEMALE and TITLES_FEMALE.has(id):
		return TITLES_FEMALE[id]
	return TITLES.get(id, "")
## Secretos: id → [nombre, gemas].
const SECRETS := {
	&"arena_rocks": ["Brillo entre las rocas", 10],
	&"arena_pillar": ["Tras el pilar caído", 10],
	&"arena_corner": ["Rincón olvidado", 10],
	# Región 1 (v0.51.0): al fondo de la grieta de la cueva; abre el cofre del gran secreto.
	&"r1_cave_hollow": ["El hueco de la grieta", 10],
	# v0.54.0: destellos escondidos del bosque.
	&"r1_alpha_den": ["La guarida del alfa", 5],
	&"r1_hollow_stump": ["El tocón hueco", 5],
	&"r1_old_fire": ["La hoguera vieja", 5],
	# v0.59.0: tras el corazón de raíz de las Raíces hondas (piso 1 de la cueva).
	&"r1_root_heart": ["Bajo el corazón de raíz", 10],
}


static func boss_achievement(boss_id: StringName) -> StringName:
	return StringName("boss_%s" % boss_id)


static func has_claimed(progression: CharacterProgression, id: StringName) -> bool:
	return progression.profile.gem_awards.has(String(id))


## Da las gemas de un logro o secreto la primera vez. Devuelve las gemas dadas (0 si ya
## se había cobrado o no existe).
static func claim(progression: CharacterProgression, id: StringName) -> int:
	var entry := _entry(id)
	if entry.is_empty() or has_claimed(progression, id):
		return 0
	progression.profile.gem_awards[String(id)] = true
	progression.wallet.add_gems(int(entry[1]))
	return int(entry[1])


static func display_name(id: StringName) -> String:
	var entry := _entry(id)
	return entry[0] if not entry.is_empty() else String(id)


## [nombre, gemas] de un logro, secreto o esquirla (vacío si no existe).
static func _entry(id: StringName) -> Array:
	if ACHIEVEMENTS.has(id):
		return ACHIEVEMENTS[id]
	if SECRETS.has(id):
		return SECRETS[id]
	if RegionOne.SHARDS.has(id):
		return [SHARD_PREFIX + String(RegionOne.SHARDS[id][3]), RegionOne.SHARD_GEMS]
	return []


## Logros que se ven en el códice: los de ACHIEVEMENTS y una línea por esquirla.
static func achievement_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in ACHIEVEMENTS:
		ids.append(id)
	for id: StringName in RegionOne.SHARDS:
		ids.append(id)
	return ids


static func gems_of(id: StringName) -> int:
	var entry := _entry(id)
	return int(entry[1]) if not entry.is_empty() else 0


## Títulos ganados por este héroe (en el orden de TITLES).
static func earned_titles(progression: CharacterProgression) -> Array[String]:
	var titles: Array[String] = []
	for id: StringName in TITLES:
		if has_claimed(progression, id):
			titles.append(title_text(id, progression))
	return titles
