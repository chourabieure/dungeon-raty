extends Node
## État de la partie + sauvegarde. Seule source de vérité pour l'argent, le stock et la progression.

const SAVE_PATH := "user://save.json"
const VERSION := 1

var money := 60
var day := 1
## Coffre de la forge : minerai et ingrédients rapportés. id -> quantité
var stock := {}
## Sac pendant une descente. id -> quantité (minerai compté dans la capacité)
var bag := {}
## Provisions emportées. id -> quantité
var pouch := {"ration": 2, "fagot": 1}
## Objets forgés invendus : [{recipe, metal, quality}]
var crafted: Array = []
## Objets en vitrine : taille SHELF, null ou {recipe, metal, quality, price}
var shelf: Array = [null, null, null, null, null, null]
## Dernier prix accepté/refusé par type : "epee/fer" -> {lo, hi}
var price_memory := {}
var levels := {"pioche": 0, "arme": 0, "armure": 0, "sac": 0, "lanterne": 0, "bottes": 0}
var deepest := 0
var bestiary := {}
## Collection du carnet : id d'objet -> 1, ou "recette/métal" -> meilleure qualité + 1. Les créatures restent dans `bestiary`.
var codex := {}
var seed_base := 1
var seen_intro := false
## Désactivé par les tests et les captures pour ne pas toucher la vraie partie.
var persist := true


func _ready() -> void:
	seed_base = randi() % 1000000
	if has_save():
		load_game()
	_catch_up()


func stat(id: String) -> float:
	return float(Db.UPGRADES[id].values[levels[id]])


func add_money(v: int) -> void:
	money = maxi(0, money + v)
	Events.money_changed.emit(money)


func bag_count() -> int:
	var n := 0
	for k: String in bag:
		if Db.METALS.has(k):
			n += bag[k]
	return n


## Ajoute au sac. Renvoie false si le minerai ne rentre plus.
func bag_add(id: String, n := 1) -> bool:
	if Db.METALS.has(id) and bag_count() + n > int(stat("sac")):
		return false
	bag[id] = bag.get(id, 0) + n
	discover(id)
	Events.bag_changed.emit()
	return true


func take(store: Dictionary, id: String, n := 1) -> bool:
	if store.get(id, 0) < n:
		return false
	store[id] -= n
	if store[id] <= 0:
		store.erase(id)
	Events.bag_changed.emit()
	return true


func give(store: Dictionary, id: String, n := 1) -> void:
	store[id] = store.get(id, 0) + n
	discover(id)
	Events.bag_changed.emit()


func discover(id: String, v := 1) -> void:
	codex[id] = maxi(codex.get(id, 0), v)


func discover_craft(it: Dictionary) -> void:
	discover("%s/%s" % [it.recipe, it.metal], int(it.quality) + 1)


## Une sauvegarde d'avant le carnet connaît déjà ce qu'elle possède.
func _catch_up() -> void:
	for store: Dictionary in [stock, pouch]:
		for id: String in store:
			discover(id)
	for it: Variant in crafted + shelf:
		if it:
			discover_craft(it)


## Fin de descente. `keep` = part du sac conservée (1.0 si remonté vivant).
func bank_bag(keep := 1.0) -> Dictionary:
	var kept := {}
	for id: String in bag:
		var n := int(floorf(bag[id] * keep))
		if n > 0:
			kept[id] = n
			stock[id] = stock.get(id, 0) + n
	bag.clear()
	Events.bag_changed.emit()
	return kept


func can_upgrade(id: String) -> bool:
	var up: Dictionary = Db.UPGRADES[id]
	var lvl: int = levels[id]
	if lvl >= up.costs.size():
		return false
	for k: String in up.costs[lvl]:
		if (money if k == "or" else stock.get(k, 0)) < up.costs[lvl][k]:
			return false
	return true


func upgrade(id: String) -> bool:
	if not can_upgrade(id):
		return false
	var cost: Dictionary = Db.UPGRADES[id].costs[levels[id]]
	for k: String in cost:
		if k == "or":
			add_money(-cost[k])
		else:
			take(stock, k, cost[k])
	levels[id] += 1
	Events.upgraded.emit(id)
	save_game()
	return true


func buy(id: String) -> bool:
	var price: int = Db.ITEMS[id].price
	if money < price:
		return false
	add_money(-price)
	give(pouch, id)
	return true


const SAVED := ["money", "day", "stock", "pouch", "crafted", "shelf", "price_memory", "levels", "deepest", "bestiary", "codex", "seed_base", "seen_intro"]


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	if not persist:
		return
	var d := {"version": VERSION}
	for k: String in SAVED:
		d[k] = get(k)
	# Écriture atomique : un crash ne corrompt jamais la sauvegarde.
	var f := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH)


func load_game() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if d is Dictionary:
		restore(d)


func restore(d: Dictionary) -> void:
	for k: String in SAVED:
		if d.has(k):
			set(k, _ints(d[k]))
	_catch_up()


## JSON ne connaît que les flottants : on remet les entiers en entiers.
func _ints(v: Variant) -> Variant:
	if v is float and v == floorf(v):
		return int(v)
	if v is Dictionary:
		for k: Variant in v:
			v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _ints(v[i])
	return v


func reset() -> void:
	var fresh: Node = (get_script() as GDScript).new()
	for k: String in SAVED:
		set(k, fresh.get(k))
	fresh.free()
	seed_base = randi() % 1000000
	bag.clear()
	_catch_up()
	save_game()
