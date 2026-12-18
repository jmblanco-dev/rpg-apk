class_name StorySpeakers
extends RefCounted
## Quién habla en los diálogos: nombre y color del retrato.
## El Viajero no habla (docs/STORY.md §12): Lumo habla por él.

const LUMO := &"lumo"
const BRAM := &"bram"
const RAMA := &"rama"
const SEFI := &"sefi"
const PIP := &"pip"
const NOCTRA := &"noctra"
const TAMSA := &"tamsa"
## v0.73.0: lo que dejaron escrito los Lumenari (las llamas de los guardianes).
const LUMENARI := &"lumenari"
## v0.75.0: vecinos de la aldea de Rama (RegionVillagers).
const BREZO := &"brezo"
const TILO := &"tilo"
const CANO := &"cano"

## id → [nombre, color]
const INFO := {
	LUMO: ["Lumo", Color(1.0, 0.86, 0.4)],
	BRAM: ["Bram", Color(1.0, 0.5, 0.25)],
	RAMA: ["Abuela Rama", Color(0.45, 0.85, 0.45)],
	SEFI: ["Sefi", Color(0.45, 0.75, 1.0)],
	PIP: ["Pip", Color(0.95, 0.7, 1.0)],
	NOCTRA: ["Noctra", Color(0.55, 0.45, 0.9)],
	TAMSA: ["Tamsa", Color(0.35, 0.85, 0.82)],
	LUMENARI: ["Eco lumenari", Color(0.7, 1.0, 0.82)],
	BREZO: ["Brezo", Color(0.96, 0.6, 0.45)],
	TILO: ["Tilo", Color(0.42, 0.88, 0.82)],
	CANO: ["Abuelo Cano", Color(0.95, 0.82, 0.45)],
}


static func display_name(id: StringName) -> String:
	return INFO[id][0] if INFO.has(id) else String(id).capitalize()


static func color(id: StringName) -> Color:
	return INFO[id][1] if INFO.has(id) else Color(0.8, 0.8, 0.9)
