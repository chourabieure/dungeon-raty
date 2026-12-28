extends RefCounted
## Vues rasantes : la roche au sol et dans les tunnels, d'un bout à l'autre. Args : strate dossier [suffixe]
func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	tree.root.get_node("Game").seed_base = 42
	var s: Variant = load("res://src/cave/cave_scene.gd").new()
	s.setup(int(a[0]))
	tree.root.add_child(s)
	for m in tree.get_nodes_in_group("monstre"):
		m.queue_free()
	s.player.hands.visible = false
	var l: CaveLayout = s.world.layout
	var plan := CavePlan.of(l)
	for id: int in [1, 2]:
		var path := plan._tunnel_path(id)
		var c := CavePlan._smooth(path)
		var o := c.get_baked_length() * 0.3
		var eye := l.ground(c.sample_baked(o))
		var d := c.sample_baked(o + 3.0) - eye
		s.player.place(eye + Vector3.UP * 0.05, atan2(-d.x, -d.z))
		s.world.focus = eye
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 600 or ((s.world._queue.size() or s.world._pending.size()) and Time.get_ticks_msec() - t < 9000):
			await tree.process_frame
		RenderingServer.render_loop_enabled = true
		for j in 6:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/t%s_%d%s.png" % [a[1], a[0], id, a[2] if a.size() > 2 else ""])
		RenderingServer.render_loop_enabled = false
