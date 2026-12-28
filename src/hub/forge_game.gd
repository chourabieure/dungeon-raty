class_name ForgeGame
extends Node3D
## Mini-jeu de forge en trois gestes : souffler (température), marteler (rythme), tremper (instant).
## Chaque étape donne une note 0..1 ; la moyenne pondérée fixe la qualité.

signal finished(item: Dictionary)

enum Step { OFF, HEAT, HAMMER, QUENCH, SHOW }

const CAMS := {
	Step.HEAT: [Vector3(-3.35, 1.25, -1.55), Vector3(-3.2, 0.92, -3.1)],
	Step.HAMMER: [Vector3(-1.62, 1.30, -0.90), Vector3(-2.25, 0.72, -0.9)],
	Step.QUENCH: [Vector3(-3.15, 1.25, -0.55), Vector3(-3.9, 0.55, -0.9)],
	Step.SHOW: [Vector3(-1.62, 1.30, -0.90), Vector3(-2.25, 0.95, -0.9)],
}

var scene: ForgeScene
var step := Step.OFF
var recipe := ""
var metal := ""
## Lus par l'interface.
var temp := 0.2
var target := 0.6
var hold := 0.0
var ring := 0.0
var hits_left := 0
var glow := 1.0
var judge := ""
var judge_t := 0.0
var notes: Array[float] = []
var result: Dictionary = {}

var _blank: MeshInstance3D
## Niveau de la forge : chauffe mieux, donc pièces un peu meilleures.
var _bonus := 0
var _vt := 0.0
var _speed := 1.0
var _hits: Array[float] = []
var _struck := false
var _in_zone := 0.0
var _time := 0.0
var _swing := 0.0


func start(r: String, m: String) -> void:
	recipe = r
	metal = m
	target = Db.METALS[m].melt
	temp = 0.15
	hold = 0.0
	_in_zone = 0.0
	_time = 0.0
	notes.clear()
	_hits.clear()
	# Tout se joue dans le repère de la forge, où qu'elle soit posée.
	var f := scene.of_type("forge")
	global_transform = f.global_transform.translated_local(-Furniture.FORGE_ORIGINE)
	_bonus = f.data.lvl
	var p := scene.player
	p.freeze(true)
	p.hands.hammer = true
	_blank = Assets.node("forge", "ebauche", self, Vector3(-3.2, 0.80 if _bonus else 0.72, -2.95), PI * 0.5)
	Assets.tint(_blank, Db.METALS[m].color)
	_go(Step.HEAT)


func _go(s: Step) -> void:
	step = s
	_time = 0.0
	var p := scene.player
	if CAMS.has(s):
		var c: Array = CAMS[s]
		p.create_tween().tween_property(p, "global_position", global_transform * c[0] - Vector3.UP * Player.EYE, 0.45).set_trans(Tween.TRANS_CUBIC)
		var d: Vector3 = global_basis * (c[1] - c[0])
		var yaw := atan2(-d.x, -d.z)
		p.create_tween().tween_property(p, "_yaw", p._yaw + wrapf(yaw - p._yaw, -PI, PI), 0.45).set_trans(Tween.TRANS_CUBIC)
		p.create_tween().tween_property(p, "_pitch", atan2(d.y, Vector2(d.x, d.z).length()), 0.45).set_trans(Tween.TRANS_CUBIC)
	match s:
		Step.HAMMER:
			hits_left = Db.RECIPES[recipe].hits
			glow = 1.0
			ring = 1.0
			_speed = 0.95 + 0.09 * Db.METALS[metal].tier
			_time = -0.6
			_blank.position = Vector3(-2.25, 0.715, -0.9)
			_blank.rotation = Vector3(0, PI * 0.5, 0)
		Step.QUENCH:
			glow = 1.0
			_blank.position = Vector3(-3.75, 0.85, -0.85)
			_blank.rotation = Vector3(PI * 0.42, 0, 0)


func active() -> bool:
	return step != Step.OFF


func _unhandled_input(e: InputEvent) -> void:
	if step == Step.OFF:
		return
	var press := e.is_action_pressed("attack") or e.is_action_pressed("jump") or e.is_action_pressed("interact")
	if press:
		get_viewport().set_input_as_handled()
		match step:
			Step.HAMMER: _hit()
			Step.QUENCH: _quench()
			Step.SHOW: _end()


func _say(q: float) -> void:
	judge = "Parfait !" if q > 0.88 else ("Bien" if q > 0.6 else ("Mou" if q > 0.3 else "Aïe"))
	judge_t = 0.7


func _process(delta: float) -> void:
	judge_t -= delta
	_time += delta
	match step:
		Step.HEAT: _heat(delta)
		Step.HAMMER: _hammer(delta)
		Step.QUENCH:
			glow = maxf(0.0, 1.0 - _time / 2.4)
			if glow <= 0.02:
				_quench()
		Step.SHOW:
			if _blank:
				_blank.rotation.y += delta * 1.2
				_blank.position.y = 0.98 + sin(_time * 2.0) * 0.02
	if _blank and step in [Step.HEAT, Step.HAMMER, Step.QUENCH]:
		_blank.set_instance_shader_parameter("heat", (temp if step == Step.HEAT else glow * 0.9))


## Maintenir pour souffler : la température a de l'inertie, il faut doser.
func _heat(delta: float) -> void:
	var pump := Input.is_action_pressed("attack") or Input.is_action_pressed("jump") or Input.is_action_pressed("interact")
	if _time < 0.5:
		pump = false
	_vt += ((1.25 if pump else -0.95) - _vt * 2.2) * delta
	temp = clampf(temp + _vt * delta * 0.85, 0.0, 1.0)
	if temp <= 0.0 or temp >= 1.0:
		_vt = 0.0
	scene.fire = lerpf(scene.fire, 1.7 if pump else 0.9, 1.0 - exp(-5.0 * delta))
	if pump and fmod(_time, 0.55) < delta:
		Sfx.at("soufflet", _blank.global_position, -4.0)
		Fx.burst("etincelle", global_transform * Vector3(-3.2, 0.95, -2.9), global_basis * Vector3(0, 0.6, 1), Color(1, 0.6, 0.2))
	var near := absf(temp - target)
	if near < 0.09:
		hold += delta / 2.4
		_in_zone += delta
	if hold >= 1.0 or _time > 14.0:
		# Note = efficacité : temps passé dans la zone / temps total après la montée.
		var q := clampf(1.25 - maxf(0.0, _time - 4.2) / 6.0, 0.0, 1.0)
		notes.append(q)
		_say(q)
		Sfx.ui("valide", -6.0)
		_go(Step.HAMMER)


func _hammer(delta: float) -> void:
	if _time < 0.0:
		return
	ring -= delta * _speed
	glow = maxf(0.25, glow - delta * 0.05)
	if ring < -0.28:
		_register(0.0)


func _hit() -> void:
	if _time < 0.0 or _struck:
		return
	# ring = 0 au moment idéal.
	var q := clampf(1.12 - absf(ring) * 4.2, 0.0, 1.0)
	_struck = true
	scene.player.hands.play("marteau", 0.34)
	get_tree().create_timer(0.10).timeout.connect(func() -> void:
		var p := global_transform * Vector3(-2.25, 0.75, -0.9 + randf_range(-0.1, 0.1))
		Fx.burst("etincelle", p, Vector3.UP, Color(1, 0.75, 0.3))
		if q > 0.88:
			Fx.burst("eclat", p, Vector3.UP, Color(1, 0.8, 0.4))
			Events.hitstop.emit(0.05)
		Sfx.at("enclume", p, 0.0 if q > 0.6 else -5.0, 0.92 + 0.16 * q + 0.03 * _hits.size())
		Events.shake.emit(0.10 + 0.18 * q)
		Controls.rumble(0.2, 0.3 + 0.6 * q, 0.09)
		_register(q))


func _register(q: float) -> void:
	if step != Step.HAMMER:
		return
	_struck = false
	_hits.append(q)
	_say(q)
	hits_left -= 1
	# L'ébauche s'étire à chaque bon coup.
	_blank.scale = Vector3(1.0 + 0.05 * _hits.size(), maxf(0.45, 1.0 - 0.06 * _hits.size()), 1.0 + 0.06 * _hits.size())
	ring = randf_range(0.75, 1.15)
	_speed += 0.05
	if hits_left <= 0:
		var s := 0.0
		for h in _hits:
			s += h
		notes.append(s / _hits.size())
		get_tree().create_timer(0.45).timeout.connect(func() -> void:
			if step == Step.HAMMER:
				_go(Step.QUENCH))
		_time = -99.0


## Fenêtre idéale : cerise sombre, glow entre 0.38 et 0.52.
func _quench() -> void:
	if _time < 0.4:
		return
	var q := clampf(1.0 - maxf(0.0, absf(glow - 0.45) - 0.06) * 3.4, 0.0, 1.0)
	notes.append(q)
	_say(q)
	Sfx.at("trempe", _blank.global_position, 0.0)
	Fx.burst("vapeur", global_transform * Vector3(-3.9, 0.6, -0.9), Vector3.UP, Color(0.85, 0.88, 0.92))
	Events.shake.emit(0.15)
	_blank.queue_free()
	var score: float = notes[0] * 0.25 + notes[1] * 0.5 + notes[2] * 0.25 + 0.035 * _bonus
	var ql := 0 if score < 0.35 else (1 if score < 0.6 else (2 if score < 0.78 else (3 if score < 0.92 else 4)))
	result = {"recipe": recipe, "metal": metal, "quality": ql}
	Game.add_craft(result)
	Game.save_game()
	_blank = Assets.craft(result, self)
	_blank.position = Vector3(-2.25, 0.98, -0.9)
	_blank.rotation.z = 0.5 if recipe in ["epee", "dague", "hache"] else 0.0
	_go(Step.SHOW)
	Sfx.ui("fanfare" if ql >= 3 else "valide", -4.0)
	if ql >= 3:
		Fx.burst("eclat", _blank.global_position, Vector3.UP, Db.QUALITIES[ql].color)


func _end() -> void:
	if _time < 0.6:
		return
	step = Step.OFF
	_blank.queue_free()
	_blank = null
	scene.player.hands.hammer = false
	scene.player.freeze(false)
	finished.emit(result)
