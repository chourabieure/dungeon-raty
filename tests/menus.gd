extends Node
## Parcourt tous les menus avec de vraies entrées clavier, manette et souris, partie neuve puis avancée.
## godot --headless --fixed-fps 60 --path . -s tests/run.gd -- menus
var G: Node
var main: Variant
var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "  KO  ", what)
	if not c: fails += 1

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func button(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e); await frames(2)

func key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); await frames(2)

func stick(x: float, y: float) -> void:
	for a: Array in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]:
		var e := InputEventJoypadMotion.new(); e.axis = a[0]; e.axis_value = a[1]; Input.parse_input_event(e)

func mouse(p: Vector2, click := false) -> void:
	var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; m.relative = Vector2(20, 0); get_viewport().push_input(m, true); await frames(2)
	if click:
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = down; get_viewport().push_input(e, true); await frames(2)

func open(id: String, a: Dictionary) -> Variant:
	main.open_menu(id, a); await frames(30)
	return main.menus[-1]

func sweep(m: Variant, what: String) -> void:
	var good := true
	for t in maxi(1, m.tabs.size()):
		var d: Dictionary = m.build.call(t)
		for r: Dictionary in d.rows + [{"fiche": d.get("fiche", {})}]:
			for id: String in [r.get("icon", ""), r.get("art", ""), r.get("fiche", {}).get("art", "")]:
				if id and UiTheme.art(id) == null: good = false; print("illustration absente : ", id)
				if id and not id.begins_with("strate") and UiTheme.art(BookMenu.silhouette(id)) == null: good = false
	for i in 30:
		await button([JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN][i % 5])
		good = good and m._focus >= 0 and m._focus <= maxi(0, m._rows.size() - 1)
	ok(good, what)

func _ready() -> void:
	var root := get_tree().root
	await get_tree().process_frame
	G = root.get_node("Game"); G.persist = false; G.seed_base = 42; G.reset()
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	while main.menus.is_empty(): await get_tree().process_frame
	main._start.call(); main.menus[0].close()
	while not main.playing or main._busy or main.hud.player.frozen: await get_tree().process_frame
	var s: Variant = main.scene; var camp := Camp.new()
	var all := {"sac": {}, "recettes": {"scene": s}, "marchand": {}, "ameliorations": {}, "vitrine": {"slot": 0, "scene": s}, "descente": {}, "camp": {"camp": camp, "player": s.player}, "pause": {"cave": true}, "reglages": {}, "coffre": {}, "mondes": {}, "inviter": {}, "plusieurs": {}, "chantier": {"scene": s}, "cuisine": {}, "sertir": {}, "poste": {"poste": "taille"}}
	# Trois étals : six places, comme une boutique lancée.
	var w: Dictionary = BuildMode.world().merged({"stock": {"bois": 99, "fibre": 99}, "money": 999}, true); var more := 0
	for c in 25: more += int(more < 2 and Chantier.act(w, {"do": "build", "type": "etal", "x": c % 5 - 2, "z": c / 5 - 2, "rot": 0}).ok)
	ok(more == 2 and G.shelf.size() == 6, "deux étals en plus")
	for full: bool in [false, true]:
		print("Partie avancée" if full else "Partie neuve")
		if full:
			G.money = 9999; G.deepest = 4; G.bag = {"viande_rat": 2, "champignon": 3, "os": 3, "chair_zombie": 1}
			for k: String in Db.METALS.keys() + Db.ITEMS.keys(): G.stock[k] = 40
			for k: String in Db.MOBS: G.bestiary[k] = 30
			for k: String in G.levels: G.levels[k] = Db.UPGRADES[k].values.size() - 1
			for i in 14: G.crafted.append({"recipe": Db.RECIPES.keys()[i % 6], "metal": Db.METAL_ORDER[i % 5], "quality": i % 5})
			G._catch_up()
		for id: String in all:
			if id == "reglages": continue
			var m: Variant = await open(id, all[id]); await sweep(m, id)
			m.close(); await frames(15)
	print("Commandes")
	var m: Variant = await open("sac", {})
	await button(JOY_BUTTON_RIGHT_SHOULDER); ok(m.tab == 1, "RB change d'onglet")
	await key(KEY_3); ok(m.tab == 2, "la touche 3 aussi")
	await key(KEY_PAGEUP); ok(m.tab == 1 and m._rows.size() == 30, "30 pièces à collectionner")
	stick(1.0, 0.0); await frames(3); ok(m._focus == 1, "stick : un seul pas"); await frames(40); ok(m._focus > 2, "stick tenu : répétition"); stick(0, 0); await frames(3)
	await mouse(m._book.position + m._cells[8].get_center()); ok(m._focus == 8, "survol à la souris")
	await mouse(m._book.position + m._tab_rects[0].get_center(), true); ok(m.tab == 0, "clic sur un onglet")
	await button(JOY_BUTTON_BACK); ok(main.menus.is_empty(), "SELECT referme le carnet"); await frames(15)
	ok(not s.player.frozen, "joueur rendu")
	m = await open("vitrine", {"slot": 2, "scene": s})
	ok(m.pages() == 2, "deux pages d'objets à vendre")
	m.select(3); await button(JOY_BUTTON_DPAD_RIGHT); ok(m._page == 1, "le bord de la grille tourne la page")
	await button(JOY_BUTTON_A); ok(G.shelf[2] != null, "objet exposé")
	var price: int = G.shelf[2].price; m.select(0); await button(JOY_BUTTON_DPAD_RIGHT); ok(G.shelf[2].price > price, "prix monté à la croix")
	await button(JOY_BUTTON_B); ok(main.menus.is_empty(), "B ferme"); await frames(15)
	m = await open("marchand", {}); var gold: int = G.money
	await mouse(m._book.position + m._cells[4].get_center()); await mouse(m._book.position + m._button.get_center(), true)
	ok(G.pouch.get("bombe", 0) == 1 and G.money < gold, "achat à la souris par le bouton"); m.close(); await frames(15)
	m = await open("pause", {"cave": false}); m.select(1); await key(KEY_ENTER); await frames(20)
	ok(main.menus.size() == 2 and not m.visible, "carnet ouvert depuis la pause"); await key(KEY_ESCAPE); await frames(5)
	ok(main.menus.size() == 1 and m.visible, "retour à la pause"); m.select(4); await key(KEY_ENTER); ok(m._sure == 4, "quitter demande confirmation"); m.select(0); ok(m._sure == -1, "et s'annule"); m.close(); await frames(15)
	ok(G.codex.get("epee/argent", 0) > 0, "collection remplie"); camp.free()
	print("ÉCHECS : ", fails); get_tree().quit(1 if fails else 0)
