extends RefCounted
## Le gobelin vu par les autres joueurs, quatre poses côte à côte dans la forge ou une grotte. Args : fichier [strate]
func run(tree: SceneTree, a: Array) -> void:
	var N: Node = tree.root.get_node("Net")
	var s: Node3D
	if a.size() > 1:
		s = load("res://src/cave/cave_scene.gd").new()
		s.setup(int(a[1]))
	else:
		s = load("res://src/hub/forge_scene.gd").new()
	RenderingServer.render_loop_enabled = false
	tree.root.add_child(s)
	if a.size() > 1:
		await s.world.ready_around
	var p: Variant = s.player
	p.hands.visible = false
	var fwd := Vector3(-sin(p._yaw), 0, -cos(p._yaw))
	var side := fwd.cross(Vector3.UP)
	var names := ["Raty", "Snik", "Morfal", "Grub"]
	var AV: Variant = load("res://src/net/avatar.gd")
	# drapeaux, yaw relatif, vitesse, geste
	var poses := [[4 + 32, PI, 0.0, ""], [4 + 32, PI + 0.6, 4.3, ""], [8 + 32, PI - 0.7, 0.0, "taille"], [4 + 32, 0.5, 0.0, "mine"]]
	var avs := []
	for i in 4:
		N.players[i + 2] = {"nom": names[i], "couleur": i, "lieu": "", "pret": true}
		var v: Variant = AV.new()
		v.id = i + 2
		s.add_child(v)
		avs.append(v)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500:
		for i in 4:
			var at: Vector3 = p.global_position + fwd * 2.0 + side * (i - 1.5) * 0.85
			var yaw: float = p._yaw + poses[i][1]
			avs[i].receive([at, yaw, 0.0, Vector3(-sin(yaw), 0, -cos(yaw)) * poses[i][2] * 0.0001, poses[i][0], 1.0, Time.get_ticks_msec() * 0.001])
			avs[i]._phase += 0.02 * poses[i][2]
			if poses[i][3]:
				avs[i]._swing = poses[i][3]; avs[i]._swing_t = 0.24
		await tree.process_frame
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(a[0])
