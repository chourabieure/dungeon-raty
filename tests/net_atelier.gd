extends "res://tests/net_base.gd"
## L'atelier à deux : creuser, bâtir, tenir la boutique, changer de tenancier. Lancé par tests/net.sh atelier.

func ware(q: int, price := 20) -> Dictionary: return {"recipe": "dague", "metal": "fer", "quality": q, "price": price}
func built(t: String) -> int: return Chantier.count(G.chantier, t)

func free_spot(type: String) -> Array:
	for z in range(-4, 5):
		for x in range(-6, 6):
			for rot in 4:
				if Chantier.can_place(G.chantier, type, x, z, rot) == "": return [x, z, rot]
	return []

func diggable() -> Vector2i:
	for z in range(-6, 7):
		for x in range(-8, 9):
			if Chantier.can_dig(G.chantier, Vector2i(x, z), 1) == "": return Vector2i(x, z)
	return Vector2i(99, 99)

## Client affiché ici, dans l'état voulu.
func client(state: int) -> Variant:
	for c: Variant in main.scene.shop.customers:
		if c.state == state: return c
	return null

func play() -> void:
	if role == "hote": await host()
	else: await guest()

func host() -> void:
	G.reset("Atelier de test"); G.money = 500; G.stock = {"bois": 200, "pierre": 200, "fibre": 200, "argile": 200, "charbon": 200, "planche": 200}
	main.leave_title(true); await ready_in("forge"); ok(N.mode == N.HOST, "héberge")
	ok(await until(func() -> bool: return N.here().size() == 1, 30.0), "l'invité arrive")
	ok(await reached("creuse"), "l'invité creuse"); ok(await until(func() -> bool: return not G.chantier.dug.is_empty()), "la case s'ouvre chez l'hôte")
	ok(await reached("bati"), "l'invité bâtit"); ok(built("tonneau") == 1 and built("etal") == 2, "le meuble existe chez l'hôte")
	ok(await until(func() -> bool: return main.scene.furniture.size() == G.chantier.built.size()), "et il est dessiné")
	# Deux constructions au même endroit au même instant
	var spot := free_spot("etal"); var n := built("etal"); S.ask("cible", {"v": spot}); ok(await reached("vise"), "l'invité vise la même case")
	main.scene.player.place(Chantier.pos(Vector2i(spot[0], spot[1])), 0.0)
	mark("top"); G.chantier_do({"do": "build", "type": "etal", "x": spot[0], "z": spot[1], "rot": spot[2]})
	ok(await reached("double"), "deux chantiers au même endroit"); ok(built("etal") == n + 1, "un seul étal est bâti (%d)" % built("etal"))
	ok(Chantier.cell_at(main.scene.player.position) != Vector2i(spot[0], spot[1]), "personne n'est coincé dedans")
	# Boutique ouverte par l'invité, tenue par l'hôte
	Engine.time_scale = 3.0
	for i in G.shelf.size(): S.patch("shelf", i, ware(i % 4))
	S.patch("shelf", 0, ware(1, 99999)); var gold: int = G.money; mark("vitrine")
	ok(await until(func() -> bool: return main.scene.shop.opened), "l'invité ouvre la boutique"); ok(main.scene.shop.running(), "l'hôte la fait tourner")
	ok(await reached("encaisse", 60.0), "l'invité encaisse"); ok(G.money > gold, "l'or est dans la caisse : +%d" % (G.money - gold))
	for i in range(1, G.shelf.size()):
		if G.shelf[i] == null: S.patch("shelf", i, ware(2))
	ok(await until(func() -> bool: return client(Customer.State.WAIT) != null, 40.0), "un client attend"); ok(not G.taken.is_empty(), "son objet est mis de côté")
	# L'hôte s'en va, l'invité reprend
	Engine.time_scale = 1.0; mark("hote_part"); await go("grotte:0")
	ok(await reached("repris", 40.0), "l'invité reprend la boutique"); ok(await reached("fin", 80.0), "la journée finit sans l'hôte"); ok(G.day == 2, "jour %d" % G.day); ok(G.taken.is_empty(), "rien n'est resté dans les mains")
	# Tout le monde part pendant qu'un client attend
	for i in range(1, G.shelf.size()): S.patch("shelf", i, ware(1))
	var full := func() -> int: return G.shelf.filter(func(x: Variant) -> bool: return x != null).size() + G.crafted.size() + G.taken.size()
	var count: int = full.call(); mark("vitrine2")
	ok(await reached("abandon", 60.0), "l'invité laisse un client en plan"); ok(not G.taken.is_empty(), "objet dans ses mains"); await go("forge")
	ok(G.taken.is_empty() and full.call() == count, "l'objet est revenu en vitrine (%d sur %d)" % [full.call(), count]); mark("ok"); await wait(1.0)

func guest() -> void:
	ok(N.join("127.0.0.1:%d" % N.port) == "", "appelle l'hôte"); await ready_in("forge")
	var s: Variant = main.scene; var shop: Variant = s.shop
	ok(s.furniture.size() == G.chantier.built.size(), "voit les %d meubles" % s.furniture.size())
	var chest: Dictionary = Chantier.first(G.chantier, "perso"); ok(not chest.is_empty(), "le coffre personnel est là")
	ok(s.furniture[chest.id].find_children("*", "Interactable", true, false).size() == 1, "et s'ouvre")
	G.stash("dague/fer/2/rubis"); main.open_menu("coffre", {"scene": s, "player": s.player}); await wait(0.2); main.menus[-1]._rows[0].act.call()
	ok(await until(func() -> bool: return G.crafted.size() == 1), "reprend un objet serti"); ok(G.crafted[0].get("gem", "") == "rubis" and G.chest.is_empty(), "la gemme est toujours dessus"); main.menus[-1].close(); await wait(0.3)
	var c := diggable(); var rep := [null]
	G.chantier_do({"do": "dig", "x": c.x, "z": c.y}, func(r: Variant) -> void: rep[0] = r)
	ok(await until(func() -> bool: return rep[0] != null), "réponse au coup de pioche : %s" % [rep[0]]); ok(await until(func() -> bool: return Chantier.is_open(G.chantier, c)), "case creusée"); mark("creuse")
	for t: String in ["tonneau", "etal"]:
		var at := free_spot(t); rep[0] = null
		if at.is_empty(): print("  --  pas de place pour ", t); continue
		G.chantier_do({"do": "build", "type": t, "x": at[0], "z": at[1], "rot": at[2]}, func(r: Variant) -> void: rep[0] = r)
		await until(func() -> bool: return rep[0] != null); ok(rep[0] is Dictionary and rep[0].ok, "bâtit %s : %s" % [t, rep[0]])
	ok(await until(func() -> bool: return s.furniture.size() == G.chantier.built.size()), "meubles dessinés"); mark("bati")
	await until(func() -> bool: return not S.read("cible").is_empty()); var v: Array = S.read("cible"); mark("vise")
	await reached("top"); rep[0] = null; G.chantier_do({"do": "build", "type": "etal", "x": v[0], "z": v[1], "rot": v[2]}, func(r: Variant) -> void: rep[0] = r)
	await until(func() -> bool: return rep[0] != null); ok(not rep[0].ok, "arrive trop tard : %s" % rep[0].why); mark("double")
	await reached("vitrine"); ok(not shop.running(), "ne tient pas la boutique"); Engine.time_scale = 3.0; ok(shop.till_prompt() != "", "au comptoir : " + shop.till_prompt()); shop.till(s.player)
	ok(await until(func() -> bool: return shop.opened), "la boutique ouvre"); ok(s.sleep_prompt() == "", "on ne dort plus")
	ok(await until(func() -> bool: return main.scene and client(Customer.State.WAIT) != null, 40.0), "voit un client attendre"); var cl: Variant = client(Customer.State.WAIT)
	ok(cl.puppet and cl.position.distance_to(Chantier.pos(Chantier.entry_cell(cl.entry))) > 3.0, "il a marché jusqu'au comptoir"); var gold: int = G.money; ok(shop.till_prompt().begins_with("Encaisser"), shop.till_prompt())
	shop.till(s.player); ok(await until(func() -> bool: return G.money > gold), "encaisse : +%d" % (G.money - gold)); mark("encaisse")
	await reached("hote_part", 60.0); ok(await until(func() -> bool: return shop.running(), 20.0), "reprend la boutique"); ok(shop.customers.all(func(x: Variant) -> bool: return not x.puppet), "dirige les clients"); mark("repris")
	var sells := func() -> bool:
		if shop._waiting(): shop.till(s.player)
		return not shop.opened
	ok(await until(sells, 90.0), "journée menée au bout"); mark("fin")
	await reached("vitrine2"); shop.till(s.player); ok(await until(func() -> bool: return client(Customer.State.WAIT) != null, 60.0), "un client attend encore")
	Engine.time_scale = 1.0; mark("abandon"); await go("grotte:0"); ok(await reached("ok", 30.0), "fini")
