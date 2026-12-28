extends RefCounted
## Jeu réel avec HUD et menus. Args : dossier
func snap(tree: SceneTree, path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
func wait(tree: SceneTree, f: Callable) -> void:
	var t := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec() - t < 25000:
		await tree.process_frame
	for i in 5:
		await tree.process_frame
func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var G: Node = tree.root.get_node("Game")
	G.seed_base = 42; G.money = 345; G.stock = {"bronze": 9, "fer": 5}; G.deepest = 1; G.levels["pioche"] = 1
	var m: Variant = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(m)
	await wait(tree, func() -> bool: return m.menus.size() == 1 and m._fade.color.a < 0.01)
	await snap(tree, a[0] + "/titre.png")
	m._start.call(); m.menus[0].close()
	await wait(tree, func() -> bool: return m.playing and not m._busy)
	m.hud._title_t = 0.0
	tree.root.get_node("Events").open_menu.emit("recettes", {"scene": m.scene, "player": m.scene.player})
	await wait(tree, func() -> bool: return true)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 400: await tree.process_frame
	await snap(tree, a[0] + "/recettes.png")
	m.menus[0].close()
	await wait(tree, func() -> bool: return true)
	m.scene.craft.start("epee", "fer")
	t = Time.get_ticks_msec()
	m.scene.craft._go(2)
	while Time.get_ticks_msec() - t < 1000: await tree.process_frame
	m.scene.craft.ring = 0.3
	await snap(tree, a[0] + "/martelage.png")
