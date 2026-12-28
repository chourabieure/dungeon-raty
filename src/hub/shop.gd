class_name Shop
extends Node
## Ouverture de la boutique : les aventuriers arrivent par les routes ouvertes, on encaisse au comptoir, la journée finit.

var scene: ForgeScene
var opened := false
var customers: Array[Customer] = []
var _left := 0
var _cd := 0.0
var _earned := 0
var _sold := 0
## Une entrée par visiteur attendu, tirée selon le débit des routes.
var _coming: Array[String] = []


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


func till(p: Player) -> void:
	if _waiting():
		_cash(p)
	else:
		open_shop()


func open_shop() -> void:
	if opened or stocked() == 0 or not Net.is_master():
		return
	var lines := Chantier.routes(Game.chantier)
	var n := Chantier.visitors(Game.chantier, lines)
	if n == 0:
		return
	opened = true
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
	Sfx.ui("cloche", -4.0)
	Events.toast.emit("La boutique est ouverte ! Encaisse au comptoir.", Color(1, 0.85, 0.5))


func _process(delta: float) -> void:
	if not opened:
		return
	_cd -= delta
	if _left > 0 and _cd <= 0.0 and customers.size() < 6 and stocked() > 0:
		_cd = randf_range(2.0, 4.5)
		_left -= 1
		var c := Customer.new()
		c.shop = self
		c.entry = _coming[_left]
		c.look = randi()
		scene.add_child(c)
		customers.append(c)
		Sfx.ui("cloche", -12.0, 1.3)
	if (_left == 0 or stocked() == 0) and customers.all(func(c: Customer) -> bool: return c.state == Customer.State.LEAVE):
		_close()


func _close() -> void:
	opened = false
	Shared.ask("fin_journee")
	Events.toast.emit("Fin de journée : %d vente%s, %d or. La grotte a bougé cette nuit." % [_sold, "s" if _sold > 1 else "", _earned], Color(1, 0.85, 0.5))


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


func _cash(_p: Player) -> void:
	var c := _waiting()
	if c == null:
		return
	var better: int = Chantier.first(Game.chantier, "comptoir").get("lvl", 0)
	var tip := roundi(c.item.price * 0.1) if c.mood > 0 and randf() < 0.5 + 0.3 * better else 0
	Game.add_money(c.item.price + tip)
	_earned += c.item.price + tip
	_sold += 1
	for i in 5:
		get_tree().create_timer(i * 0.05).timeout.connect(Sfx.ui.bind("piece", -8.0, 0.9 + i * 0.06))
	Fx.burst("eclat", _counter().global_position + Vector3.UP * 1.1, Vector3.UP, Color(1, 0.8, 0.3))
	c.paid(tip)


func gone(c: Customer) -> void:
	customers.erase(c)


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
