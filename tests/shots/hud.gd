extends RefCounted
## Affichage en jeu. Args : dossier [grotte|forge]
var _m: Variant = load("res://tests/shots/menus.gd").new()

func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var G: Node = tree.root.get_node("Game")
	G.seed_base = 42; G.money = 345; G.day = 3; G.deepest = 1; G.stock = {"bronze": 9}; G.pouch = {"brochette": 2, "corde": 1}
	var m: Variant = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(m)
	while m.menus.is_empty():
		await tree.process_frame
	m._start.call(); m.menus[0].close()
	while not m.playing or m._busy:
		await tree.process_frame
	if a[1] == "grotte":
		m._on_request("grotte", {"stratum": 1})
		while m._busy or not "world" in m.scene:
			await tree.process_frame
		await _m.wait(tree, 900)
		var p: Variant = m.scene.player
		m.hud._title_t = 3.0
		await _m.snap(tree, a[0] + "/lieu.png")
		m.hud._title_t = 0.0
		G.bag = {"bronze": 9, "fer": 5}; p.hp = 41.0; p.stamina = 70.0; p.quick = "brochette"; p.buffs = {"lueur": 88.0, "vigueur": 31.0}
		tree.root.get_node("Events").toast.emit("+2 Fer", Color(0.98, 0.94, 0.84))
		await _m.wait(tree, 700)
		await _m.snap(tree, a[0] + "/grotte.png")
		return
	m.hud._title_t = 0.0
	tree.root.get_node("Events").prompt.emit("Forger", "interact")
	await _m.wait(tree, 300)
	await _m.snap(tree, a[0] + "/maison.png")
	var c: Variant = m.scene.craft
	c.start("epee", "fer"); await _m.wait(tree, 700)
	c.set_process(false); c.temp = 0.62; c.hold = 0.55
	await _m.snap(tree, a[0] + "/chauffe.png")
	c._go(2); await _m.wait(tree, 600); c.ring = 0.35; c.hits_left = 2; c.judge = "Parfait !"; c.judge_t = 0.5
	await _m.snap(tree, a[0] + "/martelage.png")
	c._go(3); c.judge_t = 0.0; await _m.wait(tree, 600); c.glow = 0.47
	await _m.snap(tree, a[0] + "/trempe.png")
	c.notes.assign([1.0, 0.8, 0.9]); c._time = 1.0; c._quench(); await _m.wait(tree, 1100)
	await _m.snap(tree, a[0] + "/resultat.png")
