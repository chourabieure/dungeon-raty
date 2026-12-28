extends Node
## Une sauvegarde d'avant le multijoueur est convertie sans rien perdre. À lancer avec un XDG_DATA_HOME vide.
func _ready() -> void:
	await get_tree().process_frame
	var G: Node = get_tree().root.get_node("Game")
	if not Worlds.list().is_empty():
		print("Il y a déjà des mondes ici : test annulé pour ne rien toucher."); get_tree().quit(1); return
	var f := FileAccess.open(Worlds.OLD, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "money": 777, "day": 9, "stock": {"fer": 4}, "pouch": {"corde": 2}, "crafted": [{"recipe": "epee", "metal": "fer", "quality": 3}], "shelf": [{"recipe": "dague", "metal": "bronze", "quality": 1, "price": 30}, null, null, null, null, null], "price_memory": {}, "levels": {"pioche": 2, "arme": 1, "armure": 0, "sac": 1, "lanterne": 0, "bottes": 0}, "deepest": 2, "bestiary": {"rat": 5}, "codex": {}, "seed_base": 99, "seen_intro": true})); f.close()
	G.back_home()
	var good: bool = G.money == 777 and G.day == 9 and G.stock.fer == 4 and G.pouch.corde == 2 and G.levels.pioche == 2 and G.crafted.size() == 1 and G.shelf[0].price == 30 and G.deepest == 2 and G.seed_base == 99
	print("  ok  " if good else "  KO  ", "ancienne partie convertie")
	G.money = 800; G.save_game(); G.reset("Autre"); var two: bool = Worlds.list().size() == 2
	for w: Dictionary in Worlds.list():
		if w.jour == 9: G.open_world(w.id)
	var again: bool = two and G.money == 800 and G.levels.pioche == 2 and FileAccess.file_exists(Worlds.OLD)
	print("  ok  " if again else "  KO  ", "deux mondes, retour au premier, vieux fichier intact"); get_tree().quit(0 if good and again else 1)
