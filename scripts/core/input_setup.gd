class_name InputSetup
extends RefCounted
## Registra las acciones de entrada por código (teclado + mando).
## Mantenerlo aquí, y no en project.godot, hace el mapeo legible, revisable en
## git y fácil de ampliar. El joystick táctil inyecta estas mismas acciones.

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_UP := &"move_up"
const MOVE_DOWN := &"move_down"
## Ataque básico (mantener pulsado para seguir atacando).
const ATTACK := &"attack"
const DODGE := &"dodge"
## Habilidades del arma equipada: secundaria y principal (la fuerte).
const SKILL := &"skill"
const ULTIMATE := &"ultimate"
## Abrir/cerrar la ficha del héroe.
const CHARACTER := &"character"
## Abrir/cerrar el menú del juego (pausa).
const MENU := &"game_menu"
## Interactuar con lo que hay cerca (cofres, puertas, personajes).
const INTERACT := &"interact"

const MOVE_DEADZONE := 0.2

const _KEYS := {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
	&"attack": [KEY_J, KEY_ENTER],
	&"dodge": [KEY_SPACE, KEY_SHIFT],
	&"skill": [KEY_E],
	&"ultimate": [KEY_Q, KEY_R],
	&"character": [KEY_C, KEY_TAB],
	&"game_menu": [KEY_ESCAPE, KEY_M],
	&"interact": [KEY_F],
}

## Acción → [eje, signo] del stick izquierdo.
const _AXES := {
	&"move_left": [JOY_AXIS_LEFT_X, -1.0],
	&"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	&"move_down": [JOY_AXIS_LEFT_Y, 1.0],
}

static var _done := false


static func ensure_actions() -> void:
	if _done:
		return
	_done = true
	for action: StringName in _KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, MOVE_DEADZONE)
		for keycode: int in _KEYS[action]:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode as Key
			InputMap.action_add_event(action, key_event)
	for action: StringName in _AXES:
		var motion := InputEventJoypadMotion.new()
		motion.axis = _AXES[action][0] as JoyAxis
		motion.axis_value = _AXES[action][1]
		InputMap.action_add_event(action, motion)
	var attack_button := InputEventJoypadButton.new()
	attack_button.button_index = JOY_BUTTON_A
	InputMap.action_add_event(ATTACK, attack_button)
	var pad_button := InputEventJoypadButton.new()
	pad_button.button_index = JOY_BUTTON_B
	InputMap.action_add_event(DODGE, pad_button)
	var skill_button := InputEventJoypadButton.new()
	skill_button.button_index = JOY_BUTTON_X
	InputMap.action_add_event(SKILL, skill_button)
	var ultimate_button := InputEventJoypadButton.new()
	ultimate_button.button_index = JOY_BUTTON_RIGHT_SHOULDER
	InputMap.action_add_event(ULTIMATE, ultimate_button)
	var menu_button := InputEventJoypadButton.new()
	menu_button.button_index = JOY_BUTTON_Y
	InputMap.action_add_event(CHARACTER, menu_button)
	var start_button := InputEventJoypadButton.new()
	start_button.button_index = JOY_BUTTON_START
	InputMap.action_add_event(MENU, start_button)
	var interact_button := InputEventJoypadButton.new()
	interact_button.button_index = JOY_BUTTON_LEFT_SHOULDER
	InputMap.action_add_event(INTERACT, interact_button)
