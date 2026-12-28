class_name Shop
extends Node
## Ouverture de la boutique : flux de clients, réactions aux prix, encaissement au comptoir, fin de journée.

var scene: ForgeScene
var opened := false
var customers: Array[Customer] = []
var _left := 0
var _cd := 0.0
var _earned := 0
var _sold := 0


func _ready() -> void:
	Interactable.make(scene, Vector3(1.5, 1.1, -1.4), Vector3(1.0, 1.2, 2.2), _till_prompt, _cash)


func door_prompt() -> String:
	if opened:
		return ""
	return "Ouvrir la boutique" if stocked() > 0 else "Boutique fermée : la vitrine est vide"


func stocked() -> int:
	return Game.shelf.filter(func(x: Variant) -> bool: return x != null).size()


func open_shop() -> void:
	if opened or stocked() == 0:
		return
	opened = true
	_left = mini(3 + stocked(), 8)
	_cd = 1.0
	_earned = 0
	_sold = 0
	Sfx.ui("cloche", -4.0)
	Events.toast.emit("La boutique est ouverte ! Encaisse au comptoir.", Color(1, 0.85, 0.5))


func _process(delta: float) -> void:
	if not opened:
		return
	_cd -= delta
	if _left > 0 and _cd <= 0.0 and customers.size() < 4:
		_cd = randf_range(3.5, 6.5)
		_left -= 1
		var c := Customer.new()
		c.shop = self
		scene.add_child(c)
		customers.append(c)
		Sfx.ui("cloche", -12.0, 1.3)
	if (_left == 0 or stocked() == 0) and customers.is_empty():
		_close()


func _close() -> void:
	opened = false
	Game.day += 1
	Game.save_game()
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


func _till_prompt() -> String:
	var c := _waiting()
	return "Encaisser %d or" % c.item.price if c else ""


func _cash(_p: Player) -> void:
	var c := _waiting()
	if c == null:
		return
	var tip := roundi(c.item.price * 0.1) if c.mood > 0 and randf() < 0.5 else 0
	Game.add_money(c.item.price + tip)
	_earned += c.item.price + tip
	_sold += 1
	for i in 5:
		get_tree().create_timer(i * 0.05).timeout.connect(Sfx.ui.bind("piece", -8.0, 0.9 + i * 0.06))
	Fx.burst("eclat", Vector3(1.5, 1.1, -1.4), Vector3.UP, Color(1, 0.8, 0.3))
	c.paid(tip)


func gone(c: Customer) -> void:
	customers.erase(c)


func counter_spot(c: Customer) -> Vector3:
	var n := 0
	for o in customers:
		if o == c:
			break
		if o.state in [Customer.State.TO_COUNTER, Customer.State.WAIT]:
			n += 1
	return Vector3(2.35 + n * 0.62, 0, -1.2 + n * 0.12)
