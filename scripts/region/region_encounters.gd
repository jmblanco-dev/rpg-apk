class_name RegionEncounters
extends RefCounted
## Encuentros hechos a mano en el bosque (v0.75.0): no son campamentos que esperan, sino
## grupos que salen cuando el héroe llega a un sitio con historia. Cada uno sale una vez por
## partida (una marca de la historia lo recuerda) y sólo mientras tiene sentido:
##  - **Emboscada del puente**: al cruzar el puente nuevo por primera vez, lobos desde la
##    otra orilla y un champiñón por detrás.
##  - **Guardianes de la higuera**: junto a la higuera del claro de los espectros, mientras
##    siga dormida, sus raíces sueltan a quien la vigila.
##  - **Sombras del sello**: con el sello del templo en marcha, la penumbra sale a cerrar el
##    paso delante de la puerta.
## Los datos y las comprobaciones son puros (se prueban sin árbol); `RegionDirector` los
## lanza con `EnemySpawner.spawn_special`.

## id → {at, radius (al entrar se dispara), ring (distancia de aparición), members
## [[tipo, jefe]], toast, color, flag}
const LIST := {
	&"bridge_ambush": {
		"at": Vector3(57.6, 0.0, 18.0), "radius": 4.5, "ring": 6.5,
		"members": [[&"wolf", RegionOne.LEADER_WOLF], [&"wolf", ""], [&"shroom", ""]],
		"toast": "¡Emboscada en el puente!", "color": Color(1.0, 0.55, 0.4),
	},
	&"fig_guard": {
		"at": Vector3(-40.0, 0.0, -28.0), "radius": 9.0, "ring": 4.5,
		"members": [[&"wraith", RegionOne.LEADER_WRAITH], [&"wraith", ""], [&"beetle", ""]],
		"toast": "Las raíces de la higuera sueltan a sus guardianes", "color": Color(0.75, 0.6, 1.0),
		"fig": 2,
	},
	&"seal_shadows": {
		"at": RegionOne.TEMPLE_DOOR + Vector3(0.0, 0.0, 10.0), "radius": 8.0, "ring": 5.0,
		"members": [[&"wraith", RegionOne.LEADER_WRAITH], [&"wraith", ""], [&"wraith", ""], [&"wolf", ""]],
		"toast": "La penumbra no quiere que abras el sello", "color": Color(0.7, 0.5, 1.0),
	},
}


static func flag_key(id: StringName) -> String:
	return "r1_enc_%s" % id


## ¿Le toca salir a este encuentro con el héroe en `at`?
static func due(id: StringName, at: Vector3, story: StoryProgress, state: RegionState) -> bool:
	var entry: Dictionary = LIST[id]
	if story.flag(flag_key(id), false):
		return false
	var center: Vector3 = entry["at"]
	if Vector2(at.x - center.x, at.z - center.z).length() > float(entry["radius"]):
		return false
	match id:
		&"fig_guard":
			return not state.is_fig_restored(int(entry["fig"]))
		&"seal_shadows":
			return story.is_active(&"r1_seal")
	return true


## Sitios libres alrededor del encuentro, lejos del héroe si se puede (para que no salgan
## encima). Prueba un anillo y, si está tapado (río, roca), otros más abiertos.
static func spawn_points(id: StringName, hero: Vector3) -> Array[Vector3]:
	var entry: Dictionary = LIST[id]
	var center: Vector3 = entry["at"]
	var count: int = (entry["members"] as Array).size()
	var points: Array[Vector3] = []
	for ring: float in [float(entry["ring"]), float(entry["ring"]) + 2.5, float(entry["ring"]) - 2.0]:
		for step in 24:
			if points.size() >= count:
				return points
			var angle := TAU * step / 24.0
			var at := center + Vector3(cos(angle), 0.0, sin(angle)) * ring
			if ForestLayout.blocked(Vector2(at.x, at.z), 0.7) or at.distance_to(hero) < 3.0:
				continue
			if points.any(func(p: Vector3) -> bool: return p.distance_to(at) < 2.2):
				continue
			points.append(at)
	return points
