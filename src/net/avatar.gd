class_name Avatar
extends Node3D
## Le gobelin d'un autre joueur : reçoit 20 positions par seconde, les rejoue avec 100 ms de retard et s'anime tout seul.
## Assemblé en pièces comme les monstres (MobRig) : ni squelette, ni skinning.

const DELAY := 0.10
const LOW := 1
const BLOCK := 2
const LAMP := 4
const WEAPON := 8
const DEAD := 16
const FLOOR := 32
const SLIDE := 64
const HAMMER := 128
## Bras droit pendant un geste : [temps 0..1, angle X, angle Z].
const SWINGS := {
	"mine": [[0.0, 0.5, 0.0], [0.26, 2.9, 0.1], [0.44, 0.35, -0.1], [0.6, 0.5, 0.0], [1.0, 0.5, 0.0]],
	"marteau": [[0.0, 0.5, 0.0], [0.3, 2.4, 0.0], [0.5, 0.4, 0.0], [0.65, 0.7, 0.0], [1.0, 0.5, 0.0]],
	"taille": [[0.0, 1.5, 1.0], [0.22, 1.7, 1.3], [0.45, 1.2, -0.9], [0.7, 0.9, -0.7], [1.0, 0.5, 0.0]],
	"revers": [[0.0, 1.2, -0.9], [0.2, 1.4, -1.1], [0.45, 1.3, 1.0], [0.7, 1.0, 0.8], [1.0, 0.5, 0.0]],
	"estoc": [[0.0, 0.3, 0.0], [0.28, -0.4, 0.1], [0.42, 1.7, 0.0], [0.62, 1.6, 0.0], [1.0, 0.5, 0.0]],
	"parade": [[0.0, 1.5, -0.6], [0.3, 2.1, -0.9], [1.0, 1.5, -0.6]],
	"grimpe": [[0.0, 2.6, 0.0], [0.4, 3.0, 0.0], [1.0, 0.5, 0.0]],
}

var id := 0
var hp := 1.0
var flags := FLOOR
var pitch := 0.0
var velocity := Vector3.ZERO

## [heure chez l'autre joueur, position, yaw, pitch, vitesse, drapeaux, pv]
var _snaps: Array = []
## Écart entre son horloge et la nôtre, trajet le plus rapide compris : les retards du réseau ne se voient pas dans le mouvement.
var _offset := INF
var _yaw := 0.0
var _phase := 0.0
var _step := 0.0
var _parts := {}
var _body: Node3D
var _held := {}
var _lamp: OmniLight3D
var _lantern: Node3D
var _food: MeshInstance3D
var _label: Label3D
var _swing := ""
var _swing_t := 0.0
var _swing_len := 0.4
var _eat := 0.0
var _low := 0.0
var _down := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _air := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("avatar")
	visible = false
	_body = Node3D.new()
	add_child(_body)
	_part("jambe_d", "raty_jambe", Vector3(0.085, 0.34, 0.0))
	_part("jambe_g", "raty_jambe", Vector3(-0.085, 0.34, 0.0))
	_part("corps", "raty_corps", Vector3(0, 0.30, 0))
	Assets.tint(_part("foulard", "raty_foulard", Vector3(0, 0.665, 0)), Net.color(id))
	_part("tete", "raty_tete", Vector3(0, 0.72, -0.01))
	_part("oreille_d", "raty_oreille", Vector3(0.150, 0.150, 0.01), "tete")
	_part("oreille_g", "raty_oreille", Vector3(-0.150, 0.150, 0.01), "tete").scale.x = -1.0
	_part("bras_d", "raty_bras", Vector3(0.165, 0.60, 0.0))
	_part("bras_g", "raty_bras", Vector3(-0.165, 0.60, 0.0)).scale.x = -1.0
	for t: String in ["pioche", "arme", "marteau"]:
		var m := Assets.node("gobelin", t, _parts["bras_d"], Vector3(0.0, -0.345, -0.03))
		m.rotation = Vector3(-1.5, 0, 0)
		m.scale = Vector3.ONE * 0.95
		_held[t] = m
	_lantern = Assets.node("gobelin", "lanterne", self, Vector3.ZERO)
	_food = Assets.node("gobelin", "ration", _parts["bras_g"], Vector3(0, -0.36, -0.05))
	_food.visible = false
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.87, 0.68)
	_lamp.light_energy = 1.3
	_lamp.omni_range = 7.5
	_lamp.omni_attenuation = 1.25
	_lamp.light_volumetric_fog_energy = 0.6
	add_child(_lamp)
	LightBudget.register(_lamp, false)
	# Sa lanterne, tenue à bout de bras, le brûlerait : les gobelins ont leur calque, qu'elle n'éclaire pas.
	for m: VisualInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.layers = 4
	_lamp.light_cull_mask = 0xFFFFF & ~6
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font = load("res://assets/fonts/texte_gras.woff2")
	_label.font_size = 40
	_label.outline_size = 14
	_label.outline_modulate = Color(0.13, 0.075, 0.07, 0.95)
	_label.pixel_size = 0.0034
	_label.no_depth_test = true
	_label.position.y = 1.30
	add_child(_label)


func _part(k: String, piece: String, pos: Vector3, parent := "") -> MeshInstance3D:
	var m := Assets.node("raty", piece, _parts[parent] if parent else _body, pos)
	m.set_meta("pos", pos)
	_parts[k] = m
	return m


func center() -> Vector3:
	return global_position + Vector3.UP * 0.6


func receive(a: Array) -> void:
	_offset = minf(_offset + 0.0004, Time.get_ticks_msec() * 0.001 - a[6])
	_snaps.append([a[6], a[0], a[1], a[2], a[3], a[4], a[5]])
	while _snaps.size() > 12:
		_snaps.pop_front()
	if not visible:
		visible = true
		global_position = a[0]


func gesture(kind: String, a: Array) -> void:
	if kind == "geste" and SWINGS.has(a[0]):
		_swing = a[0]
		_swing_t = 0.0
		_swing_len = maxf(0.1, a[1])
		if a[0] in ["mine", "taille", "revers", "estoc"]:
			Sfx.at("souffle", center(), -12.0)
	elif kind == "mange":
		_food.mesh = Assets.mesh("gobelin", "potion" if a[0] == "potion" else "ration")
		_eat = a[1]
		Sfx.at("mange", center(), -8.0)


func _process(delta: float) -> void:
	if _snaps.is_empty():
		return
	delta = minf(delta, 0.05)
	_interpolate()
	_animate(delta)


## Entre les deux instantanés qui encadrent « il y a 100 ms » ; au-delà du dernier, on prolonge un court instant.
func _interpolate() -> void:
	var t := Time.get_ticks_msec() * 0.001 - _offset - DELAY
	while _snaps.size() > 2 and _snaps[1][0] <= t:
		_snaps.pop_front()
	var a: Array = _snaps[0]
	var b: Array = _snaps[mini(1, _snaps.size() - 1)]
	var k := clampf(inverse_lerp(a[0], b[0], t), 0.0, 1.0) if b[0] > a[0] else 1.0
	var p: Vector3 = a[1].lerp(b[1], k)
	if t > b[0]:
		p = b[1] + b[4] * minf(t - b[0], 0.15)
	if a[1].distance_to(b[1]) > 5.0:
		p = b[1]
	global_position = p
	_yaw = lerp_angle(a[2], b[2], k)
	pitch = lerpf(a[3], b[3], k)
	velocity = a[4].lerp(b[4], k)
	flags = b[5]
	hp = b[6]


func _curve(keys: Array, t: float) -> Vector2:
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var k := smoothstep(keys[i - 1][0], keys[i][0], t)
			return Vector2(lerpf(keys[i - 1][1], keys[i][1], k), lerpf(keys[i - 1][2], keys[i][2], k))
	return Vector2(keys[-1][1], keys[-1][2])


func _animate(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	var run := clampf(flat / 5.0, 0.0, 1.2)
	var grounded := flags & FLOOR != 0
	var dead := flags & DEAD != 0
	_phase += delta * (2.0 + flat * 2.1)
	var s := sin(_phase)
	var time := Time.get_ticks_msec() * 0.001
	_low = move_toward(_low, 1.0 if flags & (LOW | SLIDE) else 0.0, delta * 7.0)
	_down = move_toward(_down, 1.0 if dead else 0.0, delta * 2.6)
	if grounded and _air:
		_squash_v -= 3.5
		Sfx.at("pas", global_position, -10.0, 0.8)
	_air = not grounded
	_squash_v += (-_squash * 230.0 - _squash_v * 14.0) * delta
	_squash += _squash_v * delta
	# Pas
	if grounded and not dead and flat > 1.0 and flags & SLIDE == 0:
		_step += flat * delta
		if _step > 1.75:
			_step = 0.0
			Sfx.at("pas", global_position, -15.0, 1.0, 0.16)
	_body.rotation = Vector3(-0.10 * run - 0.5 * float(flags & SLIDE != 0) * -1.0, _yaw, s * 0.05 * run)
	_body.rotation.x -= smoothstep(0.0, 1.0, _down) * 1.45
	_body.scale = Vector3(1.0 - _squash * 0.4, 1.0 + _squash, 1.0 - _squash * 0.4).clampf(0.6, 1.4)
	var bob := absf(cos(_phase)) * 0.05 * run if grounded else 0.0
	_body.position.y = bob - 0.16 * _low + 0.12 * _down
	var stride := 0.9 * run if grounded else 0.0
	_parts["jambe_d"].rotation.x = s * stride + (0.0 if grounded else 0.7) + _low * 0.7
	_parts["jambe_g"].rotation.x = -s * stride - (0.0 if grounded else 0.4) + _low * 0.7
	_parts["corps"].rotation = Vector3(-0.35 * _low, sin(_phase) * 0.12 * run, sin(time * 1.7) * 0.01)
	var head: Node3D = _parts["tete"]
	head.position = head.get_meta("pos") + Vector3(0, sin(_phase * 2.0) * 0.012 * run, -0.05 * _low)
	head.rotation = Vector3(clampf(pitch, -0.9, 0.9) * 0.75 + 0.10 * run, sin(time * 0.8 + id) * 0.08 * (1.0 - minf(run, 1.0)), s * 0.07 * run + sin(time * 1.3) * 0.02)
	# Les oreilles traînent derrière le mouvement : tout le côté goofy est là.
	var flop := sin(_phase * 2.0 - 0.9) * 0.30 * run + sin(time * 2.1 + id) * 0.05 - clampf(velocity.y * 0.10, -0.7, 0.7)
	_parts["oreille_d"].rotation.z = flop
	_parts["oreille_g"].rotation.z = -flop
	# Bras droit : l'outil
	var arm := Vector2(0.55 - s * 0.35 * run, 0.0)
	if flags & BLOCK:
		arm = Vector2(1.5, -0.6)
	if _swing:
		_swing_t += delta / _swing_len
		if _swing_t >= 1.0:
			_swing = ""
		else:
			arm = _curve(SWINGS[_swing], _swing_t)
	_parts["bras_d"].rotation = Vector3(arm.x + clampf(pitch, -0.8, 0.8) * 0.5, 0, 0.10 + arm.y)
	# Bras gauche : la lanterne, ou le repas
	_eat = maxf(0.0, _eat - delta)
	_food.visible = _eat > 0.0
	var lit := flags & LAMP != 0 and not dead
	var left := Vector3(0.95 + s * 0.10 * run, 0, -0.18) if lit else Vector3(s * 0.7 * run, 0, -0.12)
	if _eat > 0.0:
		left = Vector3(2.0 + sin(time * 30.0) * 0.08, 0, 0.5)
	_parts["bras_g"].rotation = left
	_lantern.visible = lit and _eat <= 0.0
	_lamp.set_meta("e", 1.3)
	if _lantern.visible:
		_lantern.global_position = (_parts["bras_g"] as Node3D).global_transform * Vector3(0, -0.36, -0.02)
		_lantern.rotation = Vector3(sin(time * 3.0 + _phase) * 0.12 * (0.3 + run), _yaw, cos(time * 2.6 + _phase) * 0.12 * (0.3 + run))
		_lamp.global_position = _lantern.global_position + Vector3.DOWN * 0.12
	_lamp.light_energy = 1.3 * (1.0 + 0.07 * sin(time * 11.0 + id)) if lit else 0.0
	var tool := "marteau" if flags & HAMMER else ("arme" if flags & WEAPON else "pioche")
	for k: String in _held:
		_held[k].visible = k == tool
	_label.text = Net.player_name(id) + (" est assommé" if dead else "")
	_label.modulate = Net.color(id).lerp(Color.WHITE, 0.45) if hp > 0.35 or dead else Color(1.0, 0.45, 0.35)
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	_label.modulate.a = clampf((40.0 - d) / 10.0, 0.0, 1.0)
	_label.outline_modulate.a = _label.modulate.a
	_label.scale = Vector3.ONE * clampf(d / 7.0, 0.8, 3.0)
