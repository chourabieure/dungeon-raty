class_name Flicker
extends OmniLight3D
## Flamme : intensité et position tremblantes. Compatible LightBudget.

var base := 1.5
var _seed := randf() * 100.0
var _home := Vector3.ZERO


static func make(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float, fog := 1.0) -> Flicker:
	var f := Flicker.new()
	f.position = pos
	f.light_color = color
	f.light_energy = energy
	f.base = energy
	f.omni_range = reach
	f.omni_attenuation = 1.3
	f.light_volumetric_fog_energy = fog
	f.shadow_bias = 0.05
	parent.add_child(f)
	LightBudget.register(f)
	return f


func _ready() -> void:
	_home = position


func _process(_d: float) -> void:
	if not visible:
		return
	var t := Time.get_ticks_msec() * 0.001 + _seed
	light_energy = base * (0.86 + 0.10 * sin(t * 9.0) + 0.07 * sin(t * 17.3) + 0.05 * sin(t * 31.0))
	position = _home + Vector3(sin(t * 7.0), sin(t * 11.0), cos(t * 8.0)) * 0.015
