extends RefCounted
## Tour des décors d'une strate. Args : strate dossier [nombre] [voie]. Une image par coin mis en scène, ou le long de la voie ferrée.
func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	tree.root.get_node("Game").seed_base = 42
	var s: Variant = load("res://src/cave/cave_scene.gd").new()
	s.setup(int(a[0]))
	tree.root.add_child(s)
	for m in tree.get_nodes_in_group("monstre"):
		m.queue_free()
	s.player.hands.visible = false
	var plan := CavePlan.of(s.world.layout)
	var views: Array = []
	if a.size() > 3:
		var rails: Array = []
		for k: Vector3i in plan.by_chunk:
			for e: Array in plan.by_chunk[k]:
				if e[0] == a[3]:
					rails.append(e[1])
		for t: Transform3D in rails:
			views.append([a[3], t.origin + t.basis.z * 3.0, t.origin])
	else:
		for n in plan.anchors:
			views.append([n[0], n[1] + n[2] * 3.6, n[1] + n[2] * 0.6])
	var step := maxi(1, views.size() / int(a[2]) if a.size() > 2 else 1)
	for i in range(0, views.size(), step):
		var v: Array = views[i]
		var eye: Vector3 = s.world.layout.ground(v[1])
		var d: Vector3 = v[2] - eye
		s.player.place(eye + Vector3.UP * 0.05, atan2(-d.x, -d.z))
		s.world.focus = eye
		for j in 3:
			await tree.process_frame
		if s.world._queue.size() or s.world._pending.size():
			var t := Time.get_ticks_msec()
			while (s.world._queue.size() or s.world._pending.size()) and Time.get_ticks_msec() - t < 8000:
				await tree.process_frame
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 400:
			await tree.process_frame
		RenderingServer.render_loop_enabled = true
		for j in 6:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/s%s_%02d_%s.png" % [a[1], a[0], i, v[0]])
		print(v[0], " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		RenderingServer.render_loop_enabled = false
