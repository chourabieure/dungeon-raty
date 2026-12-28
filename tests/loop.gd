extends Node
## Joue la boucle complète sans écran, avec de vraies entrées simulées.
## godot --headless --fixed-fps 60 --path . -s tests/run.gd -- loop
var G: Node
var E: Node
var DB: Node
var main: Variant
var fails := 0

func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "  KO  ", what)
	if not c: fails += 1

## L'arrêt sur impact dure en temps réel ; ici les images défilent bien plus vite, donc on l'attend.
func frames(n: int) -> void:
	while Engine.time_scale < 1.0: await get_tree().process_frame
	for i in n: await get_tree().process_frame

func until(f: Callable, max_frames := 3600, real_ms := 20000) -> bool:
	var t := Time.get_ticks_msec()
	for i in max_frames:
		if f.call(): return true
		if Time.get_ticks_msec() - t > real_ms: return false
		await get_tree().process_frame
	return f.call()

func tap(a: String) -> void:
	var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e)
	await frames(2)
	e = InputEventAction.new(); e.action = a; e.pressed = false; Input.parse_input_event(e)
	await frames(1)

func walk_to(p: Variant, target: Vector3, max_f := 400, near := 0.5) -> bool:
	for i in max_f:
		var d: Vector3 = target - p.global_position
		if Vector2(d.x, d.z).length() < near:
			Input.action_release("move_forward"); return true
		p._yaw = atan2(-d.x, -d.z); p._pitch = 0.0
		Input.action_press("move_forward")
		if i % 45 == 44 and Vector2(p.velocity.x, p.velocity.z).length() < 1.0:
			await tap("jump")
		await get_tree().process_frame
	Input.action_release("move_forward"); return false

func _ready() -> void:
	var root := get_tree().root
	await get_tree().process_frame
	G = root.get_node("Game"); E = root.get_node("Events"); DB = root.get_node("Db")
	G.persist = false; G.seed_base = 42; G.reset(); G.seed_base = 42
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	await until(func() -> bool: return main.menus.size() == 1)
	print("Titre"); ok(main.menus.size() == 1, "menu titre affiché")
	main._start.call(); main.menus[0].close()
	await until(func() -> bool: return main.playing and not main._busy and main.hud.player and not main.hud.player.frozen)
	var p: Variant = main.scene.player
	print("Forge"); ok(not p.frozen, "joueur libre")
	await frames(30); ok(p.is_on_floor(), "au sol")
	print("Chantier")
	ok(await walk_to(p, Vector3(-4.0, 0, 4.6), 300, 0.4), "va au mur sud"); var rocks: int = G.stock.get("pierre", 0)
	for i in 10:
		if G.chantier.dug.has("-2,3"): break
		p.face(Vector3(-4.0, 0.9, 7.0)); await tap("attack"); await frames(34)
	ok(G.chantier.dug.has("-2,3") and G.stock.pierre > rocks, "case creusée : %s" % G.stock)
	await until(func() -> bool: return not main.scene.rock.busy()); await frames(4)
	ok(await walk_to(p, Vector3(-4.0, 0, 6.2), 200, 0.4), "entre dans la case creusée"); ok(await walk_to(p, Vector3(-4.0, 0, 3.6), 200, 0.4), "en ressort")
	G.stock["bois"] = 9; await tap("use_item"); await frames(10); ok(main.menus.size() == 1, "menu du chantier")
	await tap("ui_cancel"); await frames(20); main.scene.build.start("batir", "tonneau"); p.face(Vector3(-4.0, 0.0, 6.0)); await frames(3)
	ok(main.scene.build.why == "", "emplacement libre %s" % main.scene.build.why); await tap("attack"); await frames(4)
	ok(Chantier.count(G.chantier, "tonneau") == 1 and G.stock.get("bois", 0) == 6, "tonneau posé"); main.scene.build.stop()
	ok(p.tool == 0 and not main.scene.build.active(), "pioche rendue")
	ok(await walk_to(p, Vector3(-3.4, 0, 0.0), 300) and await walk_to(p, Vector3(-10.2, 0, 0.0), 600), "rejoint l'entrée de la grotte")
	p.face(Vector3(-12, 0.6, 0)); await frames(8); await tap("interact"); await frames(4)
	ok(main.menus.size() == 1, "menu de descente")
	await tap("ui_accept")
	ok(await until(func() -> bool: return main.scene is CaveScene and not main._busy), "grotte chargée")
	await frames(20); p = main.scene.player
	print("Grotte"); ok(await until(func() -> bool: return p.is_on_floor(), 200), "au sol dans la grotte")
	var world: Variant = main.scene.world
	for m in get_tree().get_nodes_in_group("monstre"): m.set_meta("keep", true)
	# Minage
	var ore: Variant = null
	for o in get_tree().get_nodes_in_group("filon"):
		if o.metal == "bronze" and (ore == null or o.position.distance_to(world.layout.start) < ore.position.distance_to(world.layout.start)): ore = o
	var spot: Vector3 = world.layout.ground(ore.position + Vector3(ore.basis.y.x, 0, ore.basis.y.z).normalized() * 1.1)
	p.place(spot + Vector3.UP * 0.2, 0.0)
	await until(func() -> bool: return world.is_loaded(p.global_position) and p.is_on_floor(), 600)
	var crits := 0; var swings := 0
	for i in 12:
		if not is_instance_valid(ore): break
		p.face(ore._weak.global_position); swings += 1; await tap("attack")
		var h: float = ore.hp; await frames(32)
		if is_instance_valid(ore) and h - ore.hp > 1.5: crits += 1
	ok(not is_instance_valid(ore), "filon brisé en %d coups (point faible visé)" % swings)
	await until(func() -> bool: return G.bag.get("bronze", 0) >= 2, 400)
	ok(G.bag.get("bronze", 0) >= 2, "minerai ramassé : %s" % G.bag)
	# Creuser
	var before: int = world.stats.applied
	# Un rat à portée prendrait le coup à la place de la roche : on écarte ceux que le minage a attirés.
	for m in get_tree().get_nodes_in_group("monstre_actif"):
		if m.global_position.distance_to(p.global_position) < 8.0: m.queue_free()
	p._pitch = -1.2; await frames(2); await tap("attack")
	var dug: bool = await until(func() -> bool: return world.stats.applied > before, 600)
	ok(dug, "la roche se creuse")
	# Combat
	await tap("swap"); await frames(50); ok(p.tool == 1, "arme en main")
	var rat: Variant = null
	for m in get_tree().get_nodes_in_group("monstre"):
		if m.id == "rat": rat = m; break
	p.place(rat.global_position + Vector3(1.5, 0.3, 0), 0.0); p.hp = 100.0
	await until(func() -> bool: return rat.is_physics_processing(), 200)
	var kills: int = G.bestiary.get("rat", 0)
	for i in 40:
		if not is_instance_valid(rat) or rat.state == 7: break
		p.face(rat.center()); await tap("attack"); await frames(16)
	ok(G.bestiary.get("rat", 0) > kills, "rat vaincu, PV restants %d" % p.hp)
	# Parade
	var foe: Variant = Mob.create("squelette", 0, world); main.scene.add_child(foe)
	foe.global_position = p.global_position + Vector3(0, 0.1, 0.9); foe.wake(); foe._player = p; await frames(3)
	for m in get_tree().get_nodes_in_group("monstre_actif"):
		if m != foe: m.sleep(); m.remove_from_group("monstre")
	await until(func() -> bool: return p._attack_t < 0.0); p._attack_buf = 0.0; p._invuln = 0.0; p.face(foe.center()); Input.action_press("block"); await frames(6); p.face(foe.center())
	var hp0: float = p.hp
	p.hurt(20, foe.center(), foe); ok(p.hp == hp0 and foe.state == 6, "parade : zéro dégât, squelette sonné")
	Input.action_release("block"); foe.hurt(999, p.global_position, 1.0)
	# Camp
	G.bag["viande_rat"] = 2
	var camp: Variant = main.scene.get_children().filter(func(c: Node) -> bool: return c is Camp)[0]
	p.place(camp.global_position + Vector3(0, 0.3, 1.7), 0.0); await until(func() -> bool: return world.is_loaded(p.global_position) and p.is_on_floor(), 600)
	p.face(camp.global_position + Vector3.UP * 0.5); await frames(8)
	await tap("interact"); ok(camp.lit, "camp allumé"); await frames(6)
	p.hp = 30.0; await tap("interact"); await frames(4); ok(main.menus.size() == 1, "menu du camp")
	if main.menus.size() == 1:
		await tap("ui_accept"); ok(p.hp >= 100.0, "repos : PV au max")
		for r: Dictionary in main.menus[0]._rows:
			if r.text == DB.ITEMS.brochette.name: r.act.call()
		ok(G.pouch.get("brochette", 0) == 1, "brochettes cuisinées")
		main.menus[0].close(); await frames(5)
	p.hp = 40.0; await tap("use_item"); await frames(70); ok(p.hp > 60.0, "manger rend des PV (%d)" % p.hp)
	# Traversée à pied jusqu'à la sortie
	var l: Variant = world.layout; var way: Array = []
	var chain: Array = l.rooms.filter(func(r: Dictionary) -> bool: return r.kind != "filon")
	for r: Dictionary in chain: way.append(r.floor)
	p.place(l.ground(l.start) + Vector3.UP * 0.3, 0.0); await until(func() -> bool: return world.is_loaded(p.global_position) and p.is_on_floor(), 600)
	for m in get_tree().get_nodes_in_group("monstre"): m.queue_free()
	await frames(3); var reached := 0
	var segs := {}
	for i in range(1, chain.size()):
		var mids: Array = l.prims.filter(func(q: Variant) -> bool: return q.type == 1 and (q.b - Vector3(0, q.r.x * 0.62, 0)).distance_to(chain[i].floor) < 0.1)
		var good := true
		for q: Variant in mids:
			if (l.prims[l.prims.find(q) - 1].a - Vector3(0, q.r.x * 0.62, 0)).distance_to(chain[i - 1].floor) < 0.1:
				good = await walk_to(p, q.a, 700, 0.9)
		if good and await walk_to(p, chain[i].floor, 700, 1.3): reached += 1
		else: break
	ok(reached == chain.size() - 1, "traversée à pied : %d/%d salles, y=%.1f" % [reached, chain.size() - 1, p.global_position.y])
	# Retour
	G.bag = {"bronze": 8, "fer": 1}
	E.request_scene.emit("forge", {"alive": true})
	ok(await until(func() -> bool: return main.scene is ForgeScene and not main._busy), "retour à la forge")
	ok(G.stock.get("bronze", 0) == 8 and G.bag.is_empty(), "sac vidé dans la réserve")
	p = main.scene.player; await frames(30)
	print("Mini-jeu de forge")
	var cg: Variant = main.scene.craft; G.take(G.stock, "bronze", 3); cg.start("epee", "bronze"); await frames(40)
	for i in 30000:
		if cg.step == 1:
			if cg.temp + cg._vt * 0.22 < cg.target: Input.action_press("attack")
			else: Input.action_release("attack")
		elif cg.step == 2:
			Input.action_release("attack")
			if cg._time > 0.0 and absf(cg.ring) < 0.03 and not cg._struck: await tap("attack")
		elif cg.step == 3:
			if cg._time > 0.5 and cg.glow < 0.47: await tap("attack")
		elif cg.step == 4: break
		await get_tree().process_frame
	ok(cg.step == 4, "forge terminée, notes %s" % [cg.notes]); await frames(50); await tap("attack")
	ok(G.crafted.size() == 1 and G.crafted[0].quality >= 3, "objet : %s" % DB.craft_name(G.crafted[0]) if G.crafted else "rien")
	await frames(3); ok(not p.frozen and not cg.active(), "joueur rendu")
	print("Boutique")
	var it: Dictionary = G.crafted.pop_back(); it.price = roundi(DB.fair_price(it) * 0.8); G.shelf[0] = it
	var it2: Dictionary = {"recipe": "dague", "metal": "fer", "quality": 1, "price": 99999}; G.shelf[1] = it2
	main.scene.refresh_shelf(); var gold: int = G.money
	p.place(Vector3(2.7, 0.05, 0), -PI * 0.5); await frames(5)
	main.scene.shop.open_shop()
	for i in 16000:
		if not main.scene.shop.opened: break
		if i % 20 == 0:
			p.face(Vector3(4.0, 1.0, 0))
			if main.scene.shop.till_prompt() != "": await tap("interact")
		await get_tree().process_frame
	ok(not main.scene.shop.opened and G.day == 2, "journée terminée")
	ok(G.money > gold, "vente encaissée : +%d or" % (G.money - gold)); ok(G.shelf[1] != null, "prix absurde refusé")
	print("Progression")
	G.money = 500; G.stock["bronze"] = 20; ok(G.upgrade("pioche") and G.stat("pioche") == 2.0, "pioche améliorée")
	var snap := {}
	for k: String in G.SAVED: snap[k] = G.get(k)
	var js := JSON.stringify(snap); G.money = 0; G.levels["pioche"] = 0; G.restore(JSON.parse_string(js))
	ok(G.money > 0 and G.levels["pioche"] == 1 and G.levels["pioche"] is int, "sauvegarde aller-retour")
	E.request_scene.emit("grotte", {"stratum": 1}); await until(func() -> bool: return main.scene is CaveScene and not main._busy); await frames(20)
	G.bag = {"fer": 10}; G.stock.erase("fer"); main.scene.player.hurt(9999, Vector3.ZERO)
	ok(await until(func() -> bool: return main.scene is ForgeScene and not main._busy, 6000), "mort : retour à la forge"); ok(G.stock.get("fer", 0) == 5, "moitié du sac perdue")
	print("ÉCHECS : ", fails); get_tree().quit(1 if fails else 0)
