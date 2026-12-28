extends Node
## Actions clavier + manette, détection du périphérique, vibrations.
## Les touches sont "physiques" : ZQSD sur un AZERTY = WASD sur un QWERTY.

const MAP := {
	"move_forward": [["k", KEY_W], ["a", JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [["k", KEY_S], ["a", JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [["k", KEY_A], ["a", JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [["k", KEY_D], ["a", JOY_AXIS_LEFT_X, 1.0]],
	"look_up": [["a", JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [["a", JOY_AXIS_RIGHT_Y, 1.0]],
	"look_left": [["a", JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [["a", JOY_AXIS_RIGHT_X, 1.0]],
	"jump": [["k", KEY_SPACE], ["b", JOY_BUTTON_A]],
	"sprint": [["k", KEY_SHIFT], ["b", JOY_BUTTON_LEFT_STICK]],
	"crouch": [["k", KEY_CTRL], ["k", KEY_C], ["b", JOY_BUTTON_RIGHT_STICK]],
	"dash": [["k", KEY_ALT], ["m", MOUSE_BUTTON_MIDDLE], ["b", JOY_BUTTON_B]],
	"attack": [["m", MOUSE_BUTTON_LEFT], ["a", JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"block": [["m", MOUSE_BUTTON_RIGHT], ["a", JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"interact": [["k", KEY_E], ["b", JOY_BUTTON_X]],
	"swap": [["k", KEY_Q], ["m", MOUSE_BUTTON_WHEEL_UP], ["m", MOUSE_BUTTON_WHEEL_DOWN], ["b", JOY_BUTTON_Y]],
	"use_item": [["k", KEY_R], ["b", JOY_BUTTON_LEFT_SHOULDER]],
	"next_item": [["k", KEY_T], ["b", JOY_BUTTON_RIGHT_SHOULDER]],
	"lantern": [["k", KEY_F], ["b", JOY_BUTTON_DPAD_UP]],
	"bag": [["k", KEY_TAB], ["b", JOY_BUTTON_BACK]],
	"pause": [["k", KEY_ESCAPE], ["b", JOY_BUTTON_START]],
	"tab_prev": [["k", KEY_PAGEUP], ["b", JOY_BUTTON_LEFT_SHOULDER]],
	"tab_next": [["k", KEY_PAGEDOWN], ["b", JOY_BUTTON_RIGHT_SHOULDER]],
}

const PAD_GLYPHS := {
	"jump": "A", "dash": "B", "interact": "X", "swap": "Y", "attack": "RT", "block": "LT",
	"sprint": "L3", "crouch": "R3", "use_item": "LB", "next_item": "RB", "lantern": "↑",
	"bag": "SELECT", "pause": "START", "ui_accept": "A", "ui_cancel": "B",
}
const MOUSE_GLYPHS := {"attack": "Clic G", "block": "Clic D"}

var pad := false


func _enter_tree() -> void:
	for action: String in MAP:
		InputMap.add_action(action, 0.18 if action.begins_with("look") or action.begins_with("move") else 0.4)
		for spec: Array in MAP[action]:
			InputMap.action_add_event(action, _make(spec))
	# Godot ne relie ni A ni B aux menus par défaut. E valide aussi, comme en jeu.
	for spec: Array in [["ui_accept", ["k", KEY_E]], ["ui_accept", ["b", JOY_BUTTON_A]], ["ui_cancel", ["b", JOY_BUTTON_B]]]:
		InputMap.action_add_event(spec[0], _make(spec[1]))


func _make(spec: Array) -> InputEvent:
	match spec[0]:
		"k":
			var e := InputEventKey.new()
			e.physical_keycode = spec[1]
			return e
		"m":
			var e := InputEventMouseButton.new()
			e.button_index = spec[1]
			return e
		"b":
			var e := InputEventJoypadButton.new()
			e.button_index = spec[1]
			return e
	var a := InputEventJoypadMotion.new()
	a.axis = spec[1]
	a.axis_value = spec[2]
	return a


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var now := pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		now = true
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 6.0):
		now = false
	if now != pad:
		pad = now
		Events.device_changed.emit(pad)


## Libellé de la touche à afficher, selon le périphérique utilisé et la disposition du clavier.
func glyph(action: String) -> String:
	if pad and PAD_GLYPHS.has(action):
		return PAD_GLYPHS[action]
	if MOUSE_GLYPHS.has(action):
		return MOUSE_GLYPHS[action]
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var code: Key = e.keycode if e.keycode else e.physical_keycode
			if e.physical_keycode and DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode)
			return OS.get_keycode_string(code)
	return "?"


func rumble(weak: float, strong: float, time: float) -> void:
	if pad and Settings.rumble:
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, weak, strong, time)
