class_name Customer
extends Node3D
## Client : entre, regarde un ou deux objets, réagit au prix, paie ou s'en va.

enum State { ENTER, BROWSE, LOOK, TO_COUNTER, WAIT, LEAVE }

const DOOR := Vector3(6.6, 0, 0)

var shop: Shop
var state := State.ENTER
var slot := -1
var item: Dictionary = {}
var mood := 0
var _seen := []
var _path: Array[Vector3] = []
var _t := 0.0
var _phase := randf() * TAU
var _body: Node3D
var _head: Node3D
var _label: Label3D
var _label_t := 0.0
var _taste := randf_range(0.92, 1.28)
var _looks := randi_range(1, 3)


func _ready() -> void:
	position = DOOR
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body = Node3D.new()
	add_child(_body)
	Assets.node("forge", ["client_a", "client_b", "client_c"].pick_random(), _body)
	_head = Assets.node("forge", ["tete_nain", "tete_elfe", "tete_orc", "tete_mage"].pick_random(), _body, Vector3(0, 1.04, -0.02))
	_body.scale = Vector3(randf_range(0.92, 1.12), randf_range(0.92, 1.15), 1.0)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font = load("res://assets/fonts/texte_gras.woff2")
	_label.font_size = 44
	_label.outline_size = 14
	_label.pixel_size = 0.004
	_label.position.y = 1.75
	_label.no_depth_test = true
	add_child(_label)
	_next()


func say(text: String, color: Color) -> void:
	_label.text = text
	_label.modulate = color
	_label_t = 2.6


func _next() -> void:
	slot = shop.pick_slot(_seen) if _seen.size() < _looks else -1
	if slot < 0:
		if _seen.is_empty():
			say("Rien pour moi…", Color(0.8, 0.8, 0.8))
		_leave()
		return
	_seen.append(slot)
	var s: Vector3 = ForgeScene.STANDS[slot]
	var stop := s + (Vector3(0.95, 0, 0) if slot == 5 else Vector3(0, 0, 0.85 if s.z < 0 else -0.85))
	_path.assign([Vector3(4.95, 0, 0), stop] if state == State.ENTER else [Vector3(4.85, 0, signf(position.z) * 1.2), stop])
	state = State.BROWSE


func _leave() -> void:
	state = State.LEAVE
	slot = -1
	_path = [Vector3(4.95, 0, signf(position.z) * 0.8), Vector3(5.2, 0, 0), DOOR]


func _process(delta: float) -> void:
	_t += delta
	_label_t -= delta
	_label.visible = _label_t > 0.0
	_label.position.y = 1.75 + 0.05 * sin(_t * 3.0)
	var moving := false
	if state == State.TO_COUNTER or state == State.WAIT:
		_path = [shop.counter_spot(self)]
	if not _path.is_empty():
		var to := _path[0] - position
		to.y = 0
		if to.length() > 0.08:
			moving = true
			position += to.normalized() * minf(1.7 * delta, to.length())
			_face(to, delta)
		else:
			_path.pop_front()
			if _path.is_empty():
				_arrived()
	_phase += delta * (9.0 if moving else 2.0)
	# Dandinement
	_body.rotation.z = sin(_phase) * (0.08 if moving else 0.012)
	_body.position.y = absf(sin(_phase)) * (0.05 if moving else 0.0)
	_head.rotation.z = -sin(_phase + 0.6) * (0.10 if moving else 0.03)
	match state:
		State.LOOK:
			_face(ForgeScene.STANDS[slot] - position, delta)
			_head.rotation.x = 0.25 + sin(_t * 2.4) * 0.08
			if _t > 2.0:
				_judge()
		State.WAIT:
			_face(Vector3(-1, 0, 0), delta)
			if _t > 28.0:
				say("Je n'ai pas toute la vie !", Color(1, 0.5, 0.4))
				Shared.ask("client_prend", {"slot": slot, "it": item})
				_leave()


func _face(dir: Vector3, delta: float) -> void:
	_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-8.0 * delta))


func _arrived() -> void:
	_t = 0.0
	match state:
		State.BROWSE:
			state = State.LOOK
		State.TO_COUNTER:
			state = State.WAIT
			say("%d or, c'est ça ?" % item.price, Color(1, 0.9, 0.6))
		State.LEAVE:
			shop.gone(self)
			queue_free()


func _judge() -> void:
	var it: Variant = Game.shelf[slot]
	if it == null:
		_next()
		return
	var fair := Db.fair_price(it)
	var ratio: float = it.price / float(fair)
	var key := "%s/%s/%d" % [it.recipe, it.metal, it.quality]
	var mem: Dictionary = Game.price_memory.get(key, {}).duplicate()
	if ratio <= _taste:
		mood = 1 if ratio < 0.85 else 0
		say(["Une affaire !", "Je prends !"][1 - mood], Color(0.6, 1.0, 0.5) if mood else Color(1, 0.95, 0.7))
		mem["ok"] = maxi(mem.get("ok", 0), it.price)
		item = it
		Shared.ask("client_prend", {"slot": slot, "it": null})
		state = State.TO_COUNTER
	else:
		say("Trop cher !" if ratio < 1.6 else "Tu rêves, gobelin !", Color(1, 0.6, 0.4))
		mem["non"] = mini(mem.get("non", 999999), it.price)
		Sfx.at("grogne", global_position + Vector3.UP, -8.0)
		Shared.ask("prix_vu", {"k": key, "mem": mem})
		_next()
		return
	Shared.ask("prix_vu", {"k": key, "mem": mem})


func paid(tip: int) -> void:
	say("Merci ! Garde %d or." % tip if tip else "Merci, au revoir.", Color(0.7, 1, 0.6))
	_leave()
