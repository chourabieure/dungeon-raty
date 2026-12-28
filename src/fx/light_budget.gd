class_name LightBudget
extends Node
## Garde allumées seulement les N lampes utiles les plus proches, et les ombres sur les toutes premières.
## Toute lampe du groupe "lampe" est prise en charge ; son énergie de base est lue dans la méta "e".

var focus: Callable
var visible_test: Callable
var _cd := 0.0


static func register(l: Light3D, shadows := true) -> void:
	l.set_meta("e", l.light_energy)
	l.set_meta("s", shadows)
	l.add_to_group("lampe")


func _process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0 or not focus.is_valid():
		return
	_cd = 0.2
	var f: Vector3 = focus.call()
	var list := []
	for l: Light3D in get_tree().get_nodes_in_group("lampe"):
		var d := l.global_position.distance_to(f)
		var reach: float = l.omni_range if l is OmniLight3D else l.spot_range
		if d > 30.0 + reach or (d > reach and visible_test.is_valid() and not visible_test.call(l.global_position)):
			l.visible = false
		else:
			list.append([d - reach * 0.5, l])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var p := Settings.preset()
	var shadows: int = p.shadows - 1
	for i in list.size():
		var l: Light3D = list[i][1]
		l.visible = i < p.lights
		var s: bool = l.get_meta("s") and shadows > 0 and i < p.lights
		# Réécrire la même valeur suffit à faire redessiner la carte d'ombre : on n'y touche que si elle change.
		if l.shadow_enabled != s:
			l.shadow_enabled = s
		if s:
			shadows -= 1
