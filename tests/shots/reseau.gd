extends RefCounted
## Deux jeux reliés, chacun photographié depuis ses propres yeux. Lancé par tests/reseau_captures.sh.
## Args : dossier hote|invite
func until(tree: SceneTree, f: Callable, sec := 60.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000:
		if f.call(): return true
		await tree.process_frame
	return false


func snap(tree: SceneTree, path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false


func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var N: Node = tree.root.get_node("Net"); var G: Node = tree.root.get_node("Game"); var S: Node = tree.root.get_node("Shared")
	S.declare("etapes", {}, false)
	S.on("etape", func(_w: int, x: Dictionary) -> bool: S.patch("etapes", x.k, 1); return true)
	var m: Variant = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(m)
	await until(tree, func() -> bool: return not m.menus.is_empty())
	var hote: bool = a[1] == "hote"
	if hote:
		G.reset("La forge de Mattis"); G.seed_base = 42; G.money = 345; G.day = 3; G.deepest = 1
		m.leave_title(true)
	else:
		N.join("127.0.0.1")
	var there := func(w: String) -> bool: return m.scene and not m._busy and N.place() == w and N.players[N.me()].pret and N.here().size() == 1
	await until(tree, there.bind("forge"))
	var other: int = N.others()[0]
	m._on_request("grotte", {"stratum": 1})
	await until(tree, there.bind("grotte:1"))
	var p: Variant = m.scene.player; var l: Variant = m.scene.world.layout
	p._invuln = 9999.0
	var r: Dictionary = l.rooms[2]
	var d := Vector3(r.floor - l.rooms[1].floor).normalized()
	var side := Vector3(d.x, 0, d.z).normalized().cross(Vector3.UP)
	var at: Vector3 = l.ground(l.rooms[1].floor + (side * 0.9 if hote else -side * 0.9 + Vector3(d.x, 0, d.z) * 1.3))
	p.place(at + Vector3.UP * 0.2, 0.0)
	await until(tree, func() -> bool: return m.scene.world.is_loaded(p.global_position) and p.is_on_floor())
	S.ask("etape", {"k": a[1]})
	await until(tree, func() -> bool: return S.read("etapes").size() >= 2)
	var av: Variant = m.scene.get_node("PlaceSync").avatars[other]
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		p.face(av.global_position + Vector3.UP * 0.75)
		await tree.process_frame
	if not hote:
		p._swap()
	m.hud._title_t = 0.0
	await snap(tree, "%s/%s.png" % [a[0], a[1]])
	S.ask("etape", {"k": a[1] + "2"})
	await until(tree, func() -> bool: return S.read("etapes").size() >= 4, 40.0)
	if hote:
		m.open_menu("inviter", {})
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 900: await tree.process_frame
		await snap(tree, a[0] + "/inviter.png")
