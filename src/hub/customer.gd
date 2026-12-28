class_name Customer
extends Node3D
## Aventurier : arrive par une route, regarde un ou plusieurs objets, réagit au prix, paie et repart d'où il vient.
## `look` (graine), `entry`, la position et le texte suffisent à l'afficher ailleurs ; toute la décision est ici.
## `puppet` : la décision se prend chez un autre joueur, on ne fait que suivre.

enum State { ENTER, BROWSE, LOOK, TO_COUNTER, WAIT, LEAVE }

const SPEED := 2.3

var shop: Shop
var entry := "est"
var look := 0
var num := 0
var puppet := false
var state := State.ENTER:
	set(v):
		state = v
		if not puppet:
			shop._publish(self)
var slot := -1
var item: Dictionary = {}
var mood := 0
var _seen := []
var _path: Array[Vector3] = []
var _aim := Vector3.ZERO
var _t := 0.0
var _phase := 0.0
var _body: Node3D
var _head: Node3D
var _label: Label3D
var _label_t := 0.0
var _taste := 1.0
var _looks := 2
var _patience := 28.0
var _lane := 0.0
var _to := Vector3.ZERO
var _to_yaw := 0.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = look
	_phase = rng.randf() * TAU
	_taste = rng.randf_range(0.92, 1.28) + Db.ENTREES[entry].bourse
	_looks = rng.randi_range(2, 4)
	_lane = rng.randf_range(-0.42, 0.42)
	_patience = Chantier.patience(Game.chantier)
	position = Chantier.pos(Chantier.entry_cell(entry))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body = Node3D.new()
	add_child(_body)
	Assets.node("forge", ["client_a", "client_b", "client_c"][rng.randi() % 3], _body)
	_head = Assets.node("forge", ["tete_nain", "tete_elfe", "tete_orc", "tete_mage"][rng.randi() % 4], _body, Vector3(0, 1.04, -0.02))
	_body.scale = Vector3(rng.randf_range(0.92, 1.12), rng.randf_range(0.92, 1.15), 1.0)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font = load("res://assets/fonts/texte_gras.woff2")
	_label.font_size = 44
	_label.outline_size = 14
	_label.pixel_size = 0.004
	_label.position.y = 1.75
	_label.no_depth_test = true
	add_child(_label)
	_to = position
	if not puppet:
		_next()


func say(text: String, color: Color, grunt := false) -> void:
	shop._show("dit", [num, text, color, grunt])
	if shop._by_num(num) == null:
		show_text(text, color, grunt)


func show_text(text: String, color: Color, grunt: bool) -> void:
	if grunt:
		Sfx.at("grogne", global_position + Vector3.UP, -8.0)
	_label.text = text
	_label.modulate = color
	_label_t = 2.6


func yaw() -> float:
	return _body.rotation.y


## Ce qu'il faut pour l'afficher ailleurs, et pour qu'un autre joueur prenne la suite.
func sheet() -> Array:
	return [num, entry, look, state, slot, item, mood, _seen, position]


func read_sheet(a: Array) -> void:
	if state != a[3]:
		_t = 0.0
	slot = a[4]
	item = a[5]
	mood = a[6]
	_seen = a[7]
	state = a[3]


func follow(pos: Vector3, face: float) -> void:
	_to = pos
	_to_yaw = face


## Le joueur qui le dirigeait est parti : on repart de son intention.
func resume() -> void:
	puppet = false
	_path.clear()
	match state:
		State.BROWSE, State.LOOK:
			var spot := shop.scene.slot_spot(slot)
			if spot.is_empty() or not _walk(spot[0]):
				_next()
				return
			_aim = spot[1]
			state = State.BROWSE
		State.TO_COUNTER, State.WAIT:
			_walk(shop.counter_spot(self))
			state = State.TO_COUNTER
		_:
			_leave()


## Suit les cases libres jusqu'à `goal` ; chacun marche un peu décalé, pour ne pas défiler en file indienne.
func _walk(goal: Vector3) -> bool:
	var cells := Chantier.path(Game.chantier, Chantier.cell_at(position), Chantier.cell_at(goal))
	_path.clear()
	for i in range(1, cells.size() - 1):
		var side := Vector3(cells[i].y - cells[i - 1].y, 0, cells[i - 1].x - cells[i].x)
		_path.append(Chantier.pos(cells[i]) + side * _lane)
	_path.append(goal)
	return not cells.is_empty()


func _next() -> void:
	slot = shop.pick_slot(_seen) if _seen.size() < _looks else -1
	var spot := shop.scene.slot_spot(slot) if slot >= 0 else []
	if spot.is_empty() or not _walk(spot[0]):
		if _seen.is_empty():
			say("Rien pour moi…", Color(0.8, 0.8, 0.8))
		_leave()
		return
	_seen.append(slot)
	_aim = spot[1]
	state = State.BROWSE


func _leave() -> void:
	slot = -1
	state = State.LEAVE
	_walk(Chantier.pos(Chantier.entry_cell(entry)))


func _process(delta: float) -> void:
	_t += delta
	_label_t -= delta
	_label.visible = _label_t > 0.0
	_label.position.y = 1.75 + 0.05 * sin(_t * 3.0)
	var moving := false
	if puppet:
		moving = position.distance_to(_to) > 0.05
		position = position.lerp(_to, 1.0 - exp(-9.0 * delta))
		_body.rotation.y = lerp_angle(_body.rotation.y, _to_yaw, 1.0 - exp(-9.0 * delta))
	elif state == State.WAIT or (state == State.TO_COUNTER and _path.size() <= 1):
		_path = [shop.counter_spot(self)]
	if not _path.is_empty():
		var to := _path[0] - position
		to.y = 0
		if to.length() > 0.08:
			moving = true
			var pace: float = Db.ROUTES[int(Game.chantier.floors.get(Chantier.key(Chantier.cell_at(position)), 0))].get("vitesse", 1.0)
			position += to.normalized() * minf(SPEED * pace * delta, to.length())
			_face(to, delta)
		else:
			_path.pop_front()
			if _path.is_empty():
				_arrived()
	_phase += delta * (10.0 if moving else 2.0)
	# Dandinement
	_body.rotation.z = sin(_phase) * (0.08 if moving else 0.012)
	_body.position.y = absf(sin(_phase)) * (0.05 if moving else 0.0)
	_head.rotation.z = -sin(_phase + 0.6) * (0.10 if moving else 0.03)
	if puppet:
		if state == State.LOOK:
			_head.rotation.x = 0.25 + sin(_t * 2.4) * 0.08
		return
	match state:
		State.LOOK:
			_face(_aim - position, delta)
			_head.rotation.x = 0.25 + sin(_t * 2.4) * 0.08
			if _t > 1.8:
				_judge()
		State.WAIT:
			if not moving:
				_face(shop.counter_dir(), delta)
			if _t > _patience:
				say("Je n'ai pas toute la vie !", Color(1, 0.5, 0.4))
				Shared.ask("client_repose", {"slot": slot})
				_leave()


func _face(dir: Vector3, delta: float) -> void:
	_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-8.0 * delta))


func _arrived() -> void:
	match state:
		State.BROWSE:
			_t = 0.0
			state = State.LOOK
		State.TO_COUNTER:
			_t = 0.0
			state = State.WAIT
			say("%d or, c'est ça ?" % item.price, Color(1, 0.9, 0.6))
		State.LEAVE:
			shop.gone(self)


func _judge() -> void:
	var it: Variant = Game.shelf[slot] if slot < Game.shelf.size() else null
	if it == null:
		_next()
		return
	var fair := Db.fair_price(it)
	var ratio: float = it.price / float(fair)
	var key := "%s/%s/%d" % [it.recipe, it.metal, it.quality]
	var mem: Dictionary = Game.price_memory.get(key, {}).duplicate()
	var owner_ := Chantier.slot_owner(Game.chantier, slot)
	var prime: float = Db.BUILDS[owner_[0].type].get("prime", 0.0) if owner_ else 0.0
	if ratio <= _taste + prime:
		mood = 1 if ratio < 0.85 else 0
		say(["Une affaire !", "Je prends !"][1 - mood], Color(0.6, 1.0, 0.5) if mood else Color(1, 0.95, 0.7))
		mem["ok"] = maxi(mem.get("ok", 0), it.price)
		item = it
		Shared.ask("client_prend", {"slot": slot})
		Shared.ask("prix_vu", {"k": key, "mem": mem})
		state = State.TO_COUNTER
		if not _walk(shop.counter_spot(self)):
			Shared.ask("client_repose", {"slot": slot})
			_leave()
	else:
		say("Trop cher !" if ratio < 1.6 else "Tu rêves, gobelin !", Color(1, 0.6, 0.4), true)
		mem["non"] = mini(mem.get("non", 999999), it.price)
		Shared.ask("prix_vu", {"k": key, "mem": mem})
		_next()


func paid(tip: int) -> void:
	say("Merci ! Garde %d or." % tip if tip else "Merci, au revoir.", Color(0.7, 1, 0.6))
	_leave()
