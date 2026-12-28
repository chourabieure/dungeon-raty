class_name Shop
extends Node
## Ouverture de la boutique : les aventuriers arrivent par les routes ouvertes, on encaisse au comptoir, la journée finit.
## À plusieurs, un seul jeu la fait tourner (`_runner`). Les autres montrent ses clients et lui envoient les gestes au comptoir ;
## s'il quitte la forge, un autre reprend la journée là où elle en est.

const RATE := 0.1

var scene: ForgeScene
var opened := false
var customers: Array[Customer] = []
var _left := 0
var _cd := 0.0
var _earned := 0
var _sold := 0
## Une entrée par visiteur attendu, tirée selon le débit des routes.
var _coming: Array[String] = []
var _runner := 0
var _num := 0
var _send := 0.0
var _known := []


func _ready() -> void:
	Net.told.connect(_told)
	Net.roster_changed.connect(_roster)


func running() -> bool:
	return opened and _runner == Net.me()


func stocked() -> int:
	return Game.shelf.filter(func(x: Variant) -> bool: return x != null).size()


func till_prompt() -> String:
	var c := _waiting()
	if c:
		return "Encaisser %d or" % c.item.price
	if opened:
		return ""
	if stocked() == 0:
		return "Boutique fermée : rien en vitrine"
	var n := Chantier.visitors(Game.chantier)
	return "Ouvrir la boutique : %d visiteurs attendus" % n if n else "Aucune route n'arrive jusqu'ici"


func till(_p: Player) -> void:
	if _waiting():
		if running():
			_cash()
		else:
			Net.tell_to(_runner, "encaisse")
	else:
		open_shop()


## Un seul joueur tranche, pour ne pas ouvrir deux fois.
func open_shop() -> void:
	if opened or stocked() == 0:
		return
	if not Net.is_master():
		Net.tell_to(Net.here().min(), "ouvre")
		return
	var lines := Chantier.routes(Game.chantier)
	var n := Chantier.visitors(Game.chantier, lines)
	if n == 0:
		return
	_coming.clear()
	var sum := 0.0
	for r: Dictionary in lines:
		sum += r.flux
	for i in n:
		var x := randf() * sum
		for r: Dictionary in lines:
			x -= r.flux
			if r.open and x <= 0.0:
				_coming.append(r.id)
				break
	_left = _coming.size()
	_cd = 0.5
	_earned = 0
	_sold = 0
	_runner = Net.me()
	opened = true
	_status()
	_show("ouverte")


func _process(delta: float) -> void:
	if not opened:
		return
	if not running():
		if _runner not in Net.here() and Net.is_master():
			_take_over()
		return
	_send += delta
	if _send > RATE and Net.active():
		_send = 0.0
		var moves := []
		for c in customers:
			moves.append([c.num, c.position, c.yaw()])
		if moves:
			Net.stream("clients", moves)
	_cd -= delta
	if _left > 0 and _cd <= 0.0 and customers.size() < 6 and stocked() > 0:
		_cd = randf_range(2.0, 4.5)
		_left -= 1
		_num += 1
		var c := _arrive(_num, _coming[_left], randi(), false)
		_status()
		_publish(c)
	if (_left == 0 or stocked() == 0) and customers.all(func(c: Customer) -> bool: return c.state == Customer.State.LEAVE):
		_close()


func _arrive(num: int, entry: String, look: int, puppet: bool) -> Customer:
	var c := Customer.new()
	c.shop = self
	c.num = num
	c.entry = entry
	c.look = look
	c.puppet = puppet
	scene.add_child(c)
	customers.append(c)
	Sfx.ui("cloche", -12.0, 1.3)
	return c


func _close() -> void:
	opened = false
	Shared.ask("fin_journee")
	_status()
	_show("fermee")


# --- À plusieurs ------------------------------------------------------------------------------------------------------

func _status() -> void:
	if Net.active():
		Net.tell("boutique", [opened, _left, _coming, _earned, _sold])


## Appelé à chaque changement d'intention d'un client.
func _publish(c: Customer) -> void:
	if Net.active() and running() and c in customers:
		Net.tell("client", c.sheet())


## Effet vu et entendu par tous ceux qui sont à la forge.
func _show(what: String, args := []) -> void:
	_effect(what, args)
	if Net.active():
		Net.tell("effet_boutique", [what, args])


func _effect(what: String, args: Array) -> void:
	match what:
		"ouverte":
			Sfx.ui("cloche", -4.0)
			Events.toast.emit("La boutique est ouverte ! Encaisse au comptoir.", Color(1, 0.85, 0.5))
		"fermee":
			Events.toast.emit("Fin de journée : %d vente%s, %d or. La grotte a bougé cette nuit." % [_sold, "s" if _sold > 1 else "", _earned], Color(1, 0.85, 0.5))
		"paye":
			for i in 5:
				get_tree().create_timer(i * 0.05).timeout.connect(Sfx.ui.bind("piece", -8.0, 0.9 + i * 0.06))
			Fx.burst("eclat", _counter().global_position + Vector3.UP * 1.1, Vector3.UP, Color(1, 0.8, 0.3))
		"dit":
			var c := _by_num(args[0])
			if c:
				c.show_text(args[1], args[2], args[3])
		"parti":
			var c := _by_num(args[0])
			if c:
				customers.erase(c)
				c.queue_free()


func _by_num(n: int) -> Customer:
	for c in customers:
		if c.num == n:
			return c
	return null


func _told(kind: String, from: int, a: Array) -> void:
	match kind:
		"ouvre":
			if Net.is_master():
				open_shop()
		"encaisse":
			if running():
				_cash()
		"boutique":
			_runner = from
			opened = a[0]
			_left = a[1]
			_coming.assign(a[2])
			_earned = a[3]
			_sold = a[4]
		"client":
			if from != _runner:
				return
			var c := _by_num(a[0])
			if c == null:
				c = _arrive(a[0], a[1], a[2], true)
				c.position = a[8]
			c.read_sheet(a)
			_num = maxi(_num, c.num)
		"clients":
			for m: Array in a:
				var c := _by_num(m[0])
				if c and c.puppet:
					c.follow(m[1], m[2])
		"effet_boutique":
			_effect(a[0], a[1])


## Quelqu'un arrive en pleine journée : on lui raconte tout.
func _roster() -> void:
	var here := Net.here()
	if running() and here.any(func(i: int) -> bool: return i not in _known):
		_status()
		for c in customers:
			_publish(c)
	_known = here


func _take_over() -> void:
	_runner = Net.me()
	_status()
	for c in customers.duplicate():
		c.resume()


# --- Comptoir ---------------------------------------------------------------------------------------------------------


## Un objet que personne n'a encore pris. Le client réserve la place dès qu'il s'approche.
func pick_slot(seen: Array) -> int:
	var free := []
	for i in Game.shelf.size():
		if Game.shelf[i] and i not in seen and not customers.any(func(c: Customer) -> bool: return c.slot == i):
			free.append(i)
	return free.pick_random() if free else -1


func _waiting() -> Customer:
	for c in customers:
		if c.state == Customer.State.WAIT:
			return c
	return null


func _cash() -> void:
	var c := _waiting()
	if c == null:
		return
	var better: int = Chantier.first(Game.chantier, "comptoir").get("lvl", 0)
	var tip := roundi(c.item.price * 0.1) if c.mood > 0 and randf() < 0.5 + 0.3 * better else 0
	Shared.ask("vendu", {"slot": c.slot, "pourboire": tip})
	_earned += c.item.price + tip
	_sold += 1
	_status()
	_show("paye")
	c.paid(tip)


func gone(c: Customer) -> void:
	_show("parti", [c.num])


func _counter() -> Furniture:
	return scene.of_type("comptoir")


## Vers le comptoir, vu du client.
func counter_dir() -> Vector3:
	return -_counter().global_basis.z


## File d'attente devant le comptoir, en travers pour rester dans la case de devant.
func counter_spot(c: Customer) -> Vector3:
	var n := 0
	for o in customers:
		if o == c:
			break
		if o.state in [Customer.State.TO_COUNTER, Customer.State.WAIT]:
			n += 1
	var f := _counter()
	return f.global_transform * Vector3([-0.55, 0.2, 0.75, -0.2, 0.5, -0.7][n % 6], 0, 1.1 + 0.6 * (n / 3))
