class_name ShaderPrewarm
extends Node3D
## Precalienta shaders al empezar la partida para evitar tirones la primera vez
## que aparece algo (primer golpe, primera muerte, primera esquiva…).
##
## En móvil, cada combinación nueva de shader y estado (transparente, aditivo,
## con esqueleto, superposición…) se compila la primera vez que se dibuja y
## congela el juego decenas o cientos de milisegundos. Aquí se dibuja una vez
## cada material y efecto del combate durante unos fotogramas, bajo el suelo y
## en miniatura (no se ve), y luego se libera todo. También rasteriza los
## dígitos de los números de daño.

const FRAMES := 4
const DEPTH := 3.0

var _frames_left := FRAMES


## Monta el precalentamiento bajo el punto `at` (normalmente el héroe).
static func run(parent: Node, at: Vector3, hero: HeroModel, enemy_scenes: Array[PackedScene]) -> ShaderPrewarm:
	var prewarm := ShaderPrewarm.new()
	prewarm.name = "ShaderPrewarm"
	parent.add_child(prewarm)
	prewarm.global_position = at - Vector3(0, DEPTH, 0)
	prewarm._build(hero, enemy_scenes)
	return prewarm


func _build(hero: HeroModel, enemy_scenes: Array[PackedScene]) -> void:
	var at := global_position
	var flash := ToonMaterials.flash(Color(1, 1, 1, 1))
	# Enemigos (sus modelos) con y sin destello o aviso.
	var x := 0.0
	for scene in enemy_scenes:
		for overlay: Material in [null, flash]:
			var model := _enemy_model(scene)
			if model == null:
				continue
			model.position = Vector3(x, 0, 0)
			x += 1.5
			if overlay:
				for mesh in model.find_children("*", "MeshInstance3D", true, false):
					(mesh as MeshInstance3D).material_overlay = overlay
	# Héroe con destello (malla con esqueleto + superposición) y residuales.
	if hero and hero.appearance:
		var copy := HeroModel.new()
		copy.apply_outfit(hero.get(&"_outfit"))
		copy.apply_appearance(hero.appearance)
		add_child(copy)
		copy.position = Vector3(-1.5, 0, 0)
		if hero.get(&"_weapon"):
			copy.set_weapon_visual(hero.get(&"_weapon"))
		for mesh in copy.get_meshes():
			mesh.material_overlay = flash
	# Variantes de materiales sin iluminación que usan efectos y proyectiles.
	var variants: Array[Material] = [
		ToonMaterials.unshaded(Color.WHITE),
		ToonMaterials.unshaded(Color(1, 1, 1, 0.5), true),
		ToonMaterials.unshaded(Color(1, 1, 1, 0.5), true, true),
		ToonMaterials.soft_particle(true),
		ToonMaterials.soft_particle(false),
		ToonMaterials.blob_shadow(),
		ToonMaterials.toon(Color.WHITE, 0.3, true),
		ToonMaterials.toon(Color.WHITE, 0.5, true, Color(1, 1, 1), 0.8, 0.8),
	]
	variants.append_array(_effect_materials())
	variants.append_array(WhirlwindFX.materials())
	variants.append(GroundFissureFX.material())
	variants.append(JudgmentSealFX.material())
	variants.append(CombatFX.pillar_material())
	variants.append(BurstFX.dome_material())
	variants.append(PortalArch.veil_material())
	for mark: CombatFX.Mark in CombatFX.Mark.values():
		variants.append(CombatFX.mark_material(mark))
	for style: CombatFX.Marker in CombatFX.Marker.values():
		variants.append(CombatFX.marker_material(style))
	variants.append(ShadowDanceFX.cut_material(Color(0.7, 0.42, 1.0)))
	variants.append(ShadowDanceFX.cut_material(ShadowDanceFX.INK))
	variants.append_array(EtherOrbFX.materials())
	variants.append(ToonMaterials.toon(GroundFissureFX.ROCK, 0.3, true))
	for i in variants.size():
		var quad := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(0.3, 0.3)
		quad.mesh = mesh
		quad.material_override = variants[i]
		add_child(quad)
		quad.position = Vector3(i * 0.4, 0.5, 1.0)
	# Efectos reales (partículas, tajo, onda), en el mismo sitio bajo el suelo.
	CombatFX.burst(at, Color(1, 1, 1), 2)
	CombatFX.slash(at, Vector3.FORWARD, 1.0, 120.0, Color(1, 1, 1))
	CombatFX.impact_flash(at)
	# v0.67.0: chispa que sube, monedas y estela en cinta.
	CombatFX.spirit_release(at)
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = at
	CombatFX.coin_burst(at, holder, 1)
	# La estela suelta sola su objetivo cuando el calentamiento se borra.
	RibbonTrail.follow(holder, Color(1, 1, 1), 0.3, 0.1)
	CombatFX.shockwave(at, Color(1, 1, 1, 0.5), 1.0)
	# v1.0: chispas con estela, aro de impacto y nubecillas (toon de Godot en MultiMesh).
	CombatFX.streaks(at, Color(1, 1, 1), 2)
	CombatFX.impact_ring(at, Color(1, 1, 1, 0.8))
	CombatFX.poof(at, Color(0.6, 0.6, 0.6), 0.3, 2)
	# Glifos de los números de daño (tamaño normal y crítico).
	for size in [46, 58, 76, 80]:
		var label := Label3D.new()
		label.text = "0123456789!¡Aturdido"
		label.font = UiStyle.font()
		label.font_size = size
		label.outline_size = 22
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.render_priority = 20
		label.outline_render_priority = 19
		label.pixel_size = 0.00001
		add_child(label)


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left == 1:
		# Residual con esqueleto: necesita que el modelo copia ya esté registrado.
		for child in get_children():
			if child is HeroModel:
				CombatFX.afterimage(child as HeroModel)
	if _frames_left <= 0:
		for child in get_children():
			if child is HeroModel:
				CombatFX._free_ghosts(child as HeroModel)
		queue_free()


## Sólo el nodo Model de la escena del enemigo (sin IA, física ni grupos).
func _enemy_model(scene: PackedScene) -> Node3D:
	var enemy := scene.instantiate()
	var model := enemy.get_node_or_null(^"Model") as Node3D
	if model == null:
		enemy.free()
		return null
	# v1.0: se monta aún dentro de su enemigo, como en el juego: así sale la misma malla (con
	# sus niveles de detalle) y la caché de ModelMerger la reaprovecha. Suelto se montaba dos
	# veces y sin caché: 440 ms para los 14 modelos del bosque.
	var data: Variant = enemy.get(&"data")
	if data and model.has_method(&"apply_data"):
		model.call(&"apply_data", data)
	enemy.remove_child(model)
	model.owner = null
	enemy.free()
	add_child(model)
	return model


## Materiales que los efectos crean bajo demanda (mismas opciones de render).
func _effect_materials() -> Array[Material]:
	var list: Array[Material] = []
	# Estela del arma.
	var trail := StandardMaterial3D.new()
	trail.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.vertex_color_use_as_albedo = true
	trail.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	list.append(trail)
	# Proyectil mágico.
	var orb := StandardMaterial3D.new()
	orb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	list.append(orb)
	# Meteoro.
	var meteor := StandardMaterial3D.new()
	meteor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	meteor.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	list.append(meteor)
	# Línea de puntería del hongo.
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.cull_mode = BaseMaterial3D.CULL_DISABLED
	list.append(line)
	# Avisos de Sylvaryn: se crean con él, a mitad de la pelea se verían por primera vez.
	for shader: Shader in [SylvarynAI.BREATH_SHADER, SylvarynAI.DIVE_LANE_SHADER]:
		var warning := ShaderMaterial.new()
		warning.shader = shader
		list.append(warning)
	return list
