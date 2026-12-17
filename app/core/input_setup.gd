extends RefCounted
## Mapa de entradas (MECHANICS.md §1), registrado em tempo de execução para
## permitir remapeamento. Só 3 ações de jogo, estilo Earn to Die:
## frente (acelerar), trás (frear e dar ré) e especial (propulsor), mais a pausa.
## No ar, frente e trás também giram o carro.

const ACTIONS := {
	"acelerar": [KEY_D, KEY_RIGHT],
	"frear": [KEY_A, KEY_LEFT],
	"propulsor": [KEY_SPACE, KEY_SHIFT],
	"pausa": [KEY_ESCAPE],
}

## Ações de jogo (as que o carro lê); "pausa" fica fora.
const GAME_ACTIONS: Array[String] = ["acelerar", "frear", "propulsor"]

const PAD := {
	"acelerar": JOY_BUTTON_A,
	"frear": JOY_BUTTON_B,
	"propulsor": JOY_BUTTON_X,
	"pausa": JOY_BUTTON_START,
}

## Eixos do gamepad: alavanca esquerda para os lados e gatilhos.
const AXES := {
	"acelerar": [[JOY_AXIS_LEFT_X, 1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"frear": [[JOY_AXIS_LEFT_X, -1.0], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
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
		for axis: Array in AXES.get(action, []):
			var jm := InputEventJoypadMotion.new()
			jm.axis = axis[0]
			jm.axis_value = axis[1]
			InputMap.action_add_event(action, jm)


static func release_all() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
