extends RefCounted
## Mapa de entradas (MECHANICS.md §1), registrado em tempo de execução para
## permitir remapeamento nas Configurações.

const ACTIONS := {
	"acelerar": [KEY_D, KEY_RIGHT],
	"frear": [KEY_A, KEY_LEFT],
	"cima": [KEY_W, KEY_UP],
	"baixo": [KEY_S, KEY_DOWN],
	"propulsor": [KEY_SPACE, KEY_SHIFT],
	"pausa": [KEY_ESCAPE],
}

const PAD := {
	"acelerar": JOY_BUTTON_A,
	"frear": JOY_BUTTON_B,
	"propulsor": JOY_BUTTON_X,
	"pausa": JOY_BUTTON_START,
}


static func register() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.3)
		for key: Key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		if PAD.has(action):
			var jb := InputEventJoypadButton.new()
			jb.button_index = PAD[action]
			InputMap.action_add_event(action, jb)
	var axis := {"acelerar": [JOY_AXIS_LEFT_X, 1.0], "frear": [JOY_AXIS_LEFT_X, -1.0],
		"cima": [JOY_AXIS_LEFT_Y, -1.0], "baixo": [JOY_AXIS_LEFT_Y, 1.0]}
	for action: String in axis:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axis[action][0]
		jm.axis_value = axis[action][1]
		InputMap.action_add_event(action, jm)


static func release_all() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
