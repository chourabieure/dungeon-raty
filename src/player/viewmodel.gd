class_name Viewmodel
extends Node3D
## Mains et outils à la première personne. Animations par poses clés + ressorts : tout reste interruptible.

## [temps 0..1, position, rotation en degrés] relatifs à la pose de repos de la main droite.
const MOVES := {
	"mine": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.26, Vector3(0.02, 0.20, 0.12), Vector3(62, -8, 8)], [0.44, Vector3(-0.12, -0.06, -0.26), Vector3(-72, 10, 14)], [0.56, Vector3(-0.11, -0.04, -0.20), Vector3(-62, 8, 12)], [1.0, Vector3.ZERO, Vector3.ZERO]],
	"taille": [[0.0, Vector3(0.06, 0.08, 0.04), Vector3(20, -20, -45)], [0.22, Vector3(0.10, 0.12, 0.05), Vector3(20, -30, -60)], [0.42, Vector3(-0.32, -0.02, -0.20), Vector3(-50, 30, 75)], [0.62, Vector3(-0.38, -0.08, -0.10), Vector3(-40, 50, 95)], [1.0, Vector3.ZERO, Vector3.ZERO]],
	"revers": [[0.0, Vector3(-0.34, 0.0, -0.05), Vector3(-10, 60, 80)], [0.2, Vector3(-0.38, 0.03, -0.02), Vector3(-10, 70, 95)], [0.42, Vector3(0.05, 0.02, -0.26), Vector3(-60, -20, -40)], [0.62, Vector3(0.14, 0.02, -0.12), Vector3(-45, -45, -70)], [1.0, Vector3.ZERO, Vector3.ZERO]],
	"estoc": [[0.0, Vector3(0.02, 0.0, 0.10), Vector3(-60, 0, 0)], [0.28, Vector3(0.04, 0.03, 0.22), Vector3(-78, 4, 0)], [0.42, Vector3(-0.16, 0.06, -0.48), Vector3(-86, 6, 0)], [0.60, Vector3(-0.15, 0.05, -0.42), Vector3(-84, 6, 0)], [1.0, Vector3.ZERO, Vector3.ZERO]],
	"parade": [[0.0, Vector3(-0.18, 0.08, -0.06), Vector3(5, 20, 62)], [0.3, Vector3(-0.22, 0.16, -0.22), Vector3(-10, 30, 80)], [1.0, Vector3(-0.18, 0.08, -0.06), Vector3(5, 20, 62)]],
	"grimpe": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.35, Vector3(-0.10, 0.18, -0.12), Vector3(-20, 0, 40)], [0.7, Vector3(-0.08, -0.22, -0.05), Vector3(-30, 0, 30)], [1.0, Vector3.ZERO, Vector3.ZERO]],
	"marteau": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.3, Vector3(-0.04, 0.16, 0.06), Vector3(48, 0, 0)], [0.5, Vector3(-0.18, -0.08, -0.22), Vector3(-78, 4, 8)], [0.62, Vector3(-0.17, -0.03, -0.18), Vector3(-60, 4, 8)], [1.0, Vector3.ZERO, Vector3.ZERO]],
}
const REST_R := Vector3(0.30, -0.27, -0.50)
const REST_L := Vector3(-0.31, -0.24, -0.50)
const REST_ROT := Vector3(-14, 8, -6)
const GUARD := [Vector3(-0.18, 0.08, -0.06), Vector3(5, 20, 62)]

var player: Player
var blocking := false
var hammer := false
var right: Node3D
var left: Node3D
var held: Dictionary = {}

var _move := ""
var _hold := 0.0
var _t := 0.0
var _len := 0.4
var _spring := Vector3.ZERO
var _spring_v := Vector3.ZERO
var _sway := Vector2.ZERO
var _last := Basis()
var _guard := 0.0
var _swap := 0.0
var _food: MeshInstance3D
var _food_t := -1.0
var _food_len := 0.7
var _lantern: MeshInstance3D
var _pend := Vector2.ZERO
var _pend_v := Vector2.ZERO


func _ready() -> void:
	right = Node3D.new()
	left = Node3D.new()
	add_child(right)
	add_child(left)
	_part(right, "poing_d")
	_part(left, "poing_g")
	held["pioche"] = _part(right, "pioche")
	held["arme"] = _part(right, "arme")
	held["marteau"] = _part(right, "marteau")
	held["pioche"].position.y = 0.02
	_lantern = _part(left, "lanterne")
	_lantern.position = Vector3(0, -0.02, -0.01)
	_food = _part(left, "ration")
	_food.position = Vector3(0.0, 0.05, -0.03)
	_food.visible = false


func _part(parent: Node3D, id: String) -> MeshInstance3D:
	var m := Assets.node("gobelin", id, parent)
	m.material_override = Assets.material("gobelin", "kit_main")
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return m


func refresh() -> void:
	for id: String in ["pioche", "arme"]:
		var lvl: int = Game.levels[id]
		Assets.tint(held[id], Db.METALS[Db.METAL_ORDER[lvl - 1]].color if lvl > 0 else Color(0.62, 0.60, 0.58))


func swap() -> void:
	_swap = 1.0


func play(id: String, length: float) -> void:
	_move = id
	_t = 0.0
	_len = length
	Events.gesture.emit("geste", [id, length])


## Arrêt sur impact limité aux mains (parties à plusieurs).
func hold(sec: float) -> void:
	_hold = maxf(_hold, sec)


func impulse(v: Vector3) -> void:
	_spring_v += v


func eat(id: String, length: float) -> void:
	var part := "potion" if id == "potion" else "ration"
	_food.mesh = Assets.mesh("gobelin", part)
	_food_t = 0.0
	_food_len = length
	Events.gesture.emit("mange", [id, length])


func _pose(id: String, t: float) -> Array:
	var keys: Array = MOVES[id]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var k := inverse_lerp(a[0], b[0], t)
			k = k * k * (3.0 - 2.0 * k)
			return [a[1].lerp(b[1], k), a[2].lerp(b[2], k)]
	return [Vector3.ZERO, Vector3.ZERO]


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if _hold > 0.0:
		_hold -= delta
		delta *= 0.06
	# Inertie de visée
	var b := player.cam.global_basis
	var rel := (_last.inverse() * b).get_euler()
	_last = b
	_sway = _sway.lerp(Vector2(clampf(rel.y, -0.12, 0.12), clampf(rel.x, -0.12, 0.12)) * 0.9, 1.0 - exp(-14.0 * delta))
	_spring_v += (-_spring * 170.0 - _spring_v * 15.0) * delta
	_spring += _spring_v * delta
	var v := player.velocity
	var speed := Vector2(v.x, v.z).length()
	var bob := Vector3(cos(player._bob) * 0.016, -absf(sin(player._bob)) * 0.022, 0) * clampf(speed / 5.0, 0.0, 1.3) if player.is_on_floor() else Vector3(0, clampf(-v.y * 0.006, -0.05, 0.05), 0)
	var breathe := Vector3(0, sin(Time.get_ticks_msec() * 0.0017) * 0.004, 0)
	var base := bob + breathe + Vector3(_sway.x, -_sway.y, 0) * 0.6 + _spring * 0.05
	_guard = move_toward(_guard, 1.0 if blocking else 0.0, delta * 9.0)
	var g := smoothstep(0.0, 1.0, _guard)
	var pos: Vector3 = GUARD[0] * g
	var rot: Vector3 = GUARD[1] * g
	if _move:
		_t += delta / _len
		if _t >= 1.0:
			_move = ""
		else:
			var p := _pose(_move, _t)
			pos += p[0]
			rot += p[1]
	# Changement d'outil : on plonge, on échange au plus bas.
	var dip := 0.0
	if _swap > 0.0:
		_swap = maxf(0.0, _swap - delta * 4.5)
		dip = sin(_swap * PI)
	var want := "marteau" if hammer else ("arme" if player.tool == Player.Tool.WEAPON else "pioche")
	if _swap < 0.5:
		for k: String in held:
			held[k].visible = k == want
	var run := 1.0 if player._sprinting and player.is_on_floor() and _move == "" else 0.0
	right.position = REST_R + base + pos + Vector3(0, -0.32 * dip, 0) + Vector3(-0.02, -0.03, 0.03) * run
	right.rotation_degrees = REST_ROT + rot + Vector3(-40 * dip, 0, _sway.x * 60.0) + Vector3(14, 0, 10) * run
	left.position = REST_L + base * Vector3(-1, 1, 1) + _spring * 0.02 + Vector3(0, -0.02, 0) * run
	left.rotation_degrees = Vector3(-6, -10, 4 + _sway.x * 40.0)
	# La lanterne pend : pendule amorti.
	_pend_v += (-_pend * 60.0 - _pend_v * 3.2) * delta + Vector2(rel.y * 9.0, -rel.x * 6.0) + Vector2(cos(player._bob), sin(player._bob * 2.0)) * speed * delta * 0.5
	_pend = (_pend + _pend_v * delta).limit_length(0.9)
	_lantern.rotation = Vector3(_pend.y - left.rotation.x - player._pitch, 0, _pend.x - left.rotation.z)
	_lantern.visible = player.lamp.visible and _food_t < 0.0
	if _food_t >= 0.0:
		_food_t += delta / _food_len
		_food.visible = _food_t < 0.85
		var k := smoothstep(0.0, 0.35, _food_t) - smoothstep(0.85, 1.0, _food_t)
		left.position += Vector3(0.22, 0.12, 0.10) * k + Vector3(0, sin(_food_t * 34.0) * 0.012, 0) * k
		left.rotation_degrees += Vector3(35, 10, 0) * k
		if _food_t >= 1.0:
			_food_t = -1.0
			_food.visible = false
	left.visible = player.lamp.visible or _food_t >= 0.0
