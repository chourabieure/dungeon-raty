extends RefCounted
## Tous les menus, sur la forge. Args : dossier [noms séparés par des virgules]
func snap(tree: SceneTree, path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false


func wait(tree: SceneTree, ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await tree.process_frame


func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var G: Node = tree.root.get_node("Game")
	G.seed_base = 42; G.money = 1345; G.day = 6; G.stock = {"bronze": 9, "fer": 5, "argent": 2, "gelee": 3, "pierre": 31, "bois": 14, "argile": 9, "fibre": 7, "planche": 4, "rubis": 1, "emeraude": 2, "sel": 2, "viande_rat": 1, "champignon": 4, "resine": 2}; G.deepest = 2
	G.levels = {"pioche": 1, "arme": 2, "armure": 0, "sac": 4, "lanterne": 1, "bottes": 0}
	G.bag = {"viande_rat": 2, "champignon": 3, "os": 1, "bronze": 4}
	G.pouch = {"ration": 2, "fagot": 1, "corde": 1, "brochette": 2}
	G.bestiary = {"rat": 17, "chauve_souris": 4, "slime": 2}
	G.crafted = [{"recipe": "hache", "metal": "fer", "quality": 3}, {"recipe": "dague", "metal": "bronze", "quality": 1}, {"recipe": "marmite", "metal": "fer", "quality": 4}]
	G.shelf = [{"recipe": "epee", "metal": "fer", "quality": 2, "price": 158}, null]
	G.price_memory = {"epee/fer/2": {"ok": 140, "non": 190}}
	G._catch_up()
	for k: String in ["poelee", "epee/bronze", "casque/bronze", "bouclier/argent"]:
		G.discover(k, 3)
	var m: Variant = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(m)
	while m.menus.is_empty() or m._fade.color.a > 0.01:
		await tree.process_frame
	var want: PackedStringArray = a[1].split(",") if a.size() > 1 else PackedStringArray()
	if want.is_empty() or "titre" in want:
		await wait(tree, 1300)
		await snap(tree, a[0] + "/titre.png")
	m._start.call(); m.menus[0].close()
	while not m.playing or m._busy:
		await tree.process_frame
	m.hud._title_t = 0.0
	if "manette" in want:
		tree.root.get_node("Controls").pad = true
	var s: Dictionary = {"scene": m.scene, "player": m.scene.player}
	var camp: Node = load("res://src/cave/camp.gd").new()
	# nom -> [menu, arguments, onglet, sélection]
	var views := {"oeuvres": ["sac", s, 1, 7], "reserve": ["sac", s, 0, 1], "bestiaire": ["sac", s, 2, 0], "inconnu": ["sac", s, 1, 21], "cuisine": ["sac", s, 3, 0], "forge": ["recettes", s, 1, 2], "marchand": ["marchand", s, 0, 1], "etabli": ["ameliorations", s, 0, 0],
		"vitrine": ["vitrine", {"slot": 1, "scene": m.scene}, 0, 0], "prix": ["vitrine", {"slot": 0, "scene": m.scene}, 0, 0], "descente": ["descente", s, 0, 1], "camp": ["camp", {"camp": camp, "player": m.scene.player}, 0, 1], "pause": ["pause", {"cave": true}, 0, 1], "reglages": ["reglages", {}, 0, 1], "page": ["sac", s, 0, 0],
		"chantier": ["chantier", s, 0, 3], "plans": ["chantier", s, 1, 3], "boutique": ["chantier", s, 2, 1], "confort": ["chantier", s, 3, 1], "routes": ["chantier", s, 4, 0], "poste": ["poste", {"scene": m.scene, "poste": "taille"}, 0, 0], "cuisine2": ["cuisine", s, 0, 7], "sertir": ["sertir", s, 2, 0],
		"coffre": ["coffre", {}, 0, 0], "plusieurs": ["plusieurs", {}, 0, 2], "inviter": ["inviter", {}, 0, 0]}
	if want.is_empty() or "coffre" in want:
		G.chest = {"potion": 1, "mithril": 3, "epee/argent/4": 1, "ragout": 2}
	if "inviter" in want or "plusieurs" in want:
		var N: Node = tree.root.get_node("Net")
		N.nick = "Raty"; N.last_address = "192.168.1.20"; N.lan = {"192.168.1.42": {"nom": "La forge de Snik, jour 12", "joueurs": 2, "t": 1 << 40}}
	if "inviter" in want:
		var N: Node = tree.root.get_node("Net")
		N.host(); N.players[1].nom = "Raty"; N.players[7] = {"nom": "Snik", "couleur": 1, "lieu": "grotte:1", "pret": false}; G.world_name = "La forge de Raty"
	for n: String in views:
		if not want.is_empty() and n not in want:
			continue
		var v: Array = views[n]
		m.open_menu(v[0], v[1])
		var b: Variant = m.menus[-1]
		if v[2] != b.tab:
			b._switch(v[2])
		b.select(v[3])
		await wait(tree, 700)
		if n == "page":
			b._switch(1)
			b._flip = 0.11
			b._book.queue_redraw()
			b.set_process(false)
		await snap(tree, "%s/%s.png" % [a[0], n])
		b.close()
		await wait(tree, 250)
	camp.free()
