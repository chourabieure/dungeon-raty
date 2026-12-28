extends RefCounted

## Le chargement ne dessine rien (rendu logiciel lent) ; on n'allume le rendu que pour les dernières images.
static func settle(tree: SceneTree, s: Node, frames := 12) -> void:
	RenderingServer.render_loop_enabled = false
	await s.world.ready_around
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 900:
		await tree.process_frame
	RenderingServer.render_loop_enabled = true
	for i in frames:
		await tree.process_frame


## Une image par gisement de la strate. Args : strate, dossier, "gisements"
func nodes(tree: SceneTree, s: Node3D, l: Variant, dir: String) -> void:
	var seen := {}
	for n: Dictionary in l.nodes:
		if seen.has(n.id):
			continue
		seen[n.id] = true
		var out: Vector3 = n.normal if absf(n.normal.y) < 0.6 else Vector3(sin(n.pos.x), 0, cos(n.pos.x))
		var best: Vector3 = n.pos
		for k in 8:
			var d := Vector3(out.x, 0, out.z).normalized().rotated(Vector3.UP, k * PI / 4.0)
			var h: Dictionary = l.march(n.pos + Vector3.UP * 0.6 + d * 0.9, d, 2.0)
			if h.is_empty() or h.pos.distance_to(n.pos) > 2.6:
				best = l.ground(n.pos + d * 1.9 + Vector3.UP * 0.6)
				break
		s.player.place(best + Vector3.UP * 0.1, 0.0)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 700 or not s.world.is_loaded(best):
			await tree.process_frame
		s.player.face(n.pos + n.normal * 0.35)
		s.player.hands.visible = false
		RenderingServer.render_loop_enabled = true
		for i in 5:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s.png" % [dir, n.id])
		RenderingServer.render_loop_enabled = false


func run(tree: SceneTree, a: Array) -> void:
	var CS: Variant = load("res://src/cave/cave_scene.gd")
	var s: Node3D = CS.new()
	s.setup(int(a[0]))
	var g: Node = tree.root.get_node("Game")
	g.seed_base = 42
	tree.root.add_child(s)
	var l: Variant = s.world.layout
	if a.size() > 2 and a[2] == "gisements":
		await s.world.ready_around
		await nodes(tree, s, l, a[1])
		return
	if a.size() > 2:
		var r: Dictionary = l.rooms[int(a[2])]
		var to: Vector3 = l.rooms[int(a[3])].floor if a.size() > 3 else l.rooms[r.from].floor
		var d: Vector3 = (to - r.floor).normalized()
		var p: Vector3 = l.ground(r.floor - Vector3(d.x, 0, d.z) * 2.5)
		s.player.place(p + Vector3.UP * 0.1, atan2(-d.x, -d.z))
	await settle(tree, s)
	var t := Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(a[1])
	var w: Dictionary = s.world.stats
	print("joueur ", s.player.global_position, " tete ", s.player.head.global_position, " foc ", s.world._focus_chunk, " applied ", w.applied)
	print("chunks visibles %d / chargés %d, draw calls %d, primitives %d, gen %.1f ms" % [w.visible, w.loaded, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), w.gen_us / 1000.0])
