extends RefCounted
## Scène de référence de la DA : une salle, le camp allumé, des monstres posés. Args : strate sortie salle regarde monstres,séparés outil
func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	tree.root.get_node("Game").seed_base = 42
	var s: Variant = load("res://src/cave/cave_scene.gd").new()
	s.setup(int(a[0]))
	tree.root.add_child(s)
	var l: Variant = s.world.layout
	var r: Dictionary = l.rooms[int(a[2])]
	var to: Vector3 = l.rooms[int(a[3])].floor
	var d: Vector3 = to - r.floor
	d = Vector3(d.x, 0, d.z).normalized()
	var p: Vector3 = l.ground(r.floor - d * 2.7)
	s.player.place(p + Vector3.UP * 0.1, atan2(-d.x, -d.z))
	if a.size() > 5 and a[5] == "arme":
		s.player.tool = 1
	for c in s.get_children():
		if c is Camp:
			c.light_up()
	for m in tree.get_nodes_in_group("monstre"):
		m.queue_free()
	await s.world.ready_around
	var ids: PackedStringArray = a[4].split(",") if a.size() > 4 else PackedStringArray()
	var side := d.cross(Vector3.UP)
	for i in ids.size():
		var m: Variant = load("res://src/mobs/mob.gd").create(ids[i], int(a[0]), s.world)
		s.add_child(m)
		var q: Vector3 = l.ground(p + d * (2.3 + 0.5 * (i % 2)) + side * (i - (ids.size() - 1) * 0.5) * 1.35)
		m.global_position = q + Vector3.UP * (1.15 if m.data.ai == "flyer" else 0.0)
		m.wake()
		m.set_physics_process(false)
		m.yaw = atan2(d.x, d.z) + PI + (0.35 if i % 2 else -0.35) + PI
		m.remove_from_group("monstre")
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 900:
		await tree.process_frame
	RenderingServer.render_loop_enabled = true
	for i in 10:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(a[1])
	print("draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
