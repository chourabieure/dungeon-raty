class_name MobRig
extends Node3D
## Corps assemblé à partir de pièces du kit "monstres" et animé par le code : pas de squelette, pas de skinning.
## À la mort, chaque pièce devient un débris.

var mob: Mob
var parts := {}

var _phase := randf() * TAU
var _squash := 0.0
var _squash_v := 0.0
var _flash := 0.0
var _lean := Vector2.ZERO


func _ready() -> void:
	match mob.id:
		"rat":
			_p("corps", "rat_corps", Vector3.ZERO)
			_p("tete", "rat_tete", Vector3(0, 0.20, -0.20))
			_p("queue", "rat_queue", Vector3(0, 0.17, 0.25))
			for i in 4:
				_p("patte%d" % i, "rat_patte", Vector3(-0.10 if i % 2 else 0.10, 0.11, -0.12 if i < 2 else 0.17))
		"chauve_souris":
			_p("corps", "chauve_corps", Vector3.ZERO)
			_p("aile_d", "chauve_aile", Vector3(0.08, 0.02, 0.02))
			_p("aile_g", "chauve_aile", Vector3(-0.08, 0.02, 0.02)).scale.x = -1.0
			for k: String in ["aile_d", "aile_g"]:
				parts[k].material_override = Assets.material("monstres", "kit_double")
		"slime":
			_p("corps", "slime_corps", Vector3.ZERO).material_override = _jelly()
			_p("yeux", "slime_yeux", Vector3(0, 0, -0.02))
			_p("dedans", "slime_dedans", Vector3(0.03, 0.06, 0.05))
			if mob.depth >= 3:
				Assets.tint(parts["dedans"], Color(0.6, 0.8, 1.0))
		"squelette":
			_p("torse", "sq_torse", Vector3(0, 0.80, 0))
			_p("tete", "sq_crane", Vector3(0, 1.30, -0.02))
			_p("bras_d", "sq_bras", Vector3(0.19, 1.22, 0))
			_p("bras_g", "sq_bras", Vector3(-0.19, 1.22, 0))
			_p("jambe_d", "sq_jambe", Vector3(0.09, 0.74, 0))
			_p("jambe_g", "sq_jambe", Vector3(-0.09, 0.74, 0))
			var e := Assets.node("monstres", "sq_epee", parts["bras_d"], Vector3(0.02, -0.52, -0.09))
			e.rotation_degrees.x = -80
		"zombie":
			_p("torse", "zo_torse", Vector3(0, 0.70, 0))
			_p("tete", "zo_tete", Vector3(0, 1.24, -0.06))
			_p("bras_d", "zo_bras", Vector3(0.24, 1.12, 0))
			_p("bras_g", "zo_bras", Vector3(-0.24, 1.12, 0))
			_p("jambe_d", "zo_jambe", Vector3(0.10, 0.70, 0))
			_p("jambe_g", "zo_jambe", Vector3(-0.10, 0.70, 0))
			var l := Flicker.make(parts["tete"], Vector3(0, 0.42, -0.08), Color(1, 0.7, 0.35), 0.7, 3.2, 0.4)
			l.set_meta("s", false)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT


func _p(k: String, piece: String, pos: Vector3) -> MeshInstance3D:
	var m := Assets.node("monstres", piece, self, pos)
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.set_meta("pos", pos)
	parts[k] = m
	return m


static var _jelly_mat: ShaderMaterial


func _jelly() -> ShaderMaterial:
	if _jelly_mat == null:
		_jelly_mat = ShaderMaterial.new()
		_jelly_mat.shader = load("res://shaders/gelee.gdshader")
		var ink := ShaderMaterial.new()
		ink.shader = load("res://shaders/contour.gdshader")
		_jelly_mat.next_pass = ink
	return _jelly_mat


func pop() -> void:
	_squash_v += 5.5


func hit() -> void:
	_flash = 1.0
	_squash_v -= 7.0
	_lean = Vector2(randf_range(-0.3, 0.3), 0.35)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var v := Vector2(mob.velocity.x, mob.velocity.z).length()
	_phase += delta * (2.0 + v * 3.2)
	_squash_v += (-_squash * 260.0 - _squash_v * 13.0) * delta
	_squash += _squash_v * delta
	_lean = _lean.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 7.0)
		for m: MeshInstance3D in parts.values():
			m.set_instance_shader_parameter("flash", _flash * 0.8)
	rotation = Vector3(_lean.y, mob.yaw, _lean.x)
	scale = Vector3(1.0 - _squash * 0.5, 1.0 + _squash, 1.0 - _squash * 0.5).clampf(0.5, 1.6)
	var wind := clampf(mob.t / mob.data.windup, 0.0, 1.0) if mob.state == Mob.State.WINDUP else 0.0
	var strike := 1.0 - clampf(mob.t / 0.26, 0.0, 1.0) if mob.state == Mob.State.STRIKE else 0.0
	var dizzy := sin(Time.get_ticks_msec() * 0.02) if mob.state == Mob.State.STAGGER else 0.0
	call("_anim_" + mob.id, v, wind, strike, dizzy)


func _rot(k: String, x: float, y := 0.0, z := 0.0) -> void:
	parts[k].rotation = Vector3(x, y, z)


func _anim_rat(v: float, wind: float, strike: float, dizzy: float) -> void:
	var run := clampf(v / 3.0, 0.0, 1.0)
	for i in 4:
		_rot("patte%d" % i, sin(_phase * 1.6 + (PI if i in [1, 2] else 0.0)) * 0.9 * run)
	parts["corps"].position.y = absf(sin(_phase * 1.6)) * 0.05 * run - wind * 0.05
	_rot("corps", sin(_phase * 1.6) * 0.10 * run + wind * 0.22 - strike * 0.3)
	parts["tete"].position = parts["tete"].get_meta("pos") + Vector3(0, parts["corps"].position.y + sin(_phase * 1.6 + 1.0) * 0.02, wind * 0.09 - strike * 0.12)
	_rot("tete", wind * 0.4 - strike * 0.5, sin(_phase * 0.5) * 0.25 * (1.0 - run), dizzy * 0.4)
	_rot("queue", 0.1, sin(_phase * 1.1) * 0.6)


func _anim_chauve_souris(_v: float, wind: float, strike: float, dizzy: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _phase * 0.02
	var f := sin(t * 24.0) * (0.95 - wind * 0.6) + wind * 0.5
	_rot("aile_d", 0, 0, f)
	_rot("aile_g", 0, 0, -f)
	parts["corps"].position.y = -sin(t * 24.0) * 0.035
	_rot("corps", -0.15 + wind * 0.5 - strike * 0.8, 0, dizzy * 0.5)


func _anim_slime(_v: float, wind: float, strike: float, dizzy: float) -> void:
	var air := clampf(mob.velocity.y * 0.06, -0.25, 0.3) if not mob.is_on_floor() else -wind * 0.25
	var w := sin(_phase * 1.5) * 0.04
	var s := Vector3(1.0 - air * 0.5 - w, 1.0 + air + w, 1.0 - air * 0.5 - w)
	for k: String in ["corps", "yeux", "dedans"]:
		parts[k].scale = s
	parts["yeux"].position = Vector3(sin(_phase * 0.7) * 0.02, strike * 0.05, -0.02 - strike * 0.06)
	_rot("dedans", sin(_phase * 0.4) * 0.3, _phase * 0.15, dizzy * 0.5)


func _anim_squelette(v: float, wind: float, strike: float, dizzy: float) -> void:
	_biped(v, wind, strike, dizzy, 1.0)


func _anim_zombie(v: float, wind: float, strike: float, dizzy: float) -> void:
	_biped(v, wind, strike, dizzy, 0.7)
	if wind == 0.0 and strike == 0.0:
		_rot("bras_d", 1.2 + sin(_phase) * 0.12, 0, 0.1)
		_rot("bras_g", 1.35 + cos(_phase) * 0.12, 0, -0.1)


func _biped(v: float, wind: float, strike: float, dizzy: float, k: float) -> void:
	var run := clampf(v / 2.0, 0.0, 1.0)
	var s := sin(_phase * k)
	_rot("jambe_d", s * 0.65 * run)
	_rot("jambe_g", -s * 0.65 * run)
	var bob := absf(cos(_phase * k)) * 0.05 * run
	for p: String in ["torse", "tete", "bras_d", "bras_g"]:
		parts[p].position = parts[p].get_meta("pos") + Vector3(s * 0.02 * run, bob, 0)
	_rot("torse", -0.08 * run + wind * 0.15 - strike * 0.35, wind * 0.4 - strike * 0.5, s * 0.06 * run + dizzy * 0.12)
	_rot("tete", sin(_phase * 0.6) * 0.08, sin(_phase * 0.35) * 0.2, s * 0.12 * run + dizzy * 0.6)
	_rot("bras_d", wind * 2.7 + strike * 0.6 - s * 0.5 * run + 0.25 * (1.0 - wind), 0, 0.12)
	_rot("bras_g", s * 0.5 * run + wind * 0.4, 0, -0.12)


## Éparpille les pièces.
func die(dir: Vector3) -> void:
	set_process(false)
	var tw := create_tween().set_parallel()
	for k: String in parts:
		var m: MeshInstance3D = parts[k]
		m.set_instance_shader_parameter("flash", 0.0)
		var start := m.global_position
		var vel := dir * randf_range(1.0, 3.0) + Vector3(randf_range(-1.5, 1.5), randf_range(2.0, 4.0), randf_range(-1.5, 1.5))
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var floor_y := mob.global_position.y + 0.06 - (0.0 if mob.data.ai != "flyer" else 1.2)
		var r0 := m.rotation
		tw.tween_method(func(x: float) -> void:
			var p := start + vel * x + Vector3.DOWN * 6.0 * x * x
			p.y = maxf(p.y, floor_y)
			m.global_position = p
			if p.y > floor_y:
				m.rotation = r0 + spin * x, 0.0, 1.1, 1.1)
	tw.chain().tween_interval(1.4)
	tw.chain().tween_property(self, "scale", Vector3.ONE * 0.01, 0.35)
	tw.chain().tween_callback(mob.queue_free)
