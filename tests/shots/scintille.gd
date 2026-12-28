extends RefCounted
## Chasse au scintillement et aux objets qui surgissent. Args : strate dossier [nombre de vues]
## Pour chaque vue, trois images, tout ce qui bouge étant figé :
##   A  normale ; B  caméra décalée d'un millimètre : des pixels qui changent en masse = surfaces confondues (z-fighting) ;
##   C  sans aucun masquage (chunks, distances) : une différence avec A = objet qui disparaît sous les yeux du joueur.

func run(tree: SceneTree, a: Array) -> void:
	RenderingServer.render_loop_enabled = false
	tree.root.get_node("Game").seed_base = 42
	var s: Variant = load("res://src/cave/cave_scene.gd").new()
	s.setup(int(a[0]))
	tree.root.add_child(s)
	for m in tree.get_nodes_in_group("monstre"):
		m.queue_free()
	s.player.hands.visible = false
	s.env.volumetric_fog_enabled = false
	s.env.glow_enabled = false
	var l: CaveLayout = s.world.layout
	var views: Array = []
	for r in l.rooms:
		if r.from >= 0:
			var p: Vector3 = l.rooms[r.from].floor
			var d: Vector3 = r.floor - p
			views.append([p + d * 0.12, d])
			views.append([r.floor, d.rotated(Vector3.UP, 2.0)])
	var n := int(a[2]) if a.size() > 2 else 8
	var worst := {"fight": 0.0, "pop": 0.0}
	var bad := 0
	for i in range(0, views.size(), maxi(1, views.size() / n)):
		var eye := l.ground(views[i][0])
		var d: Vector3 = views[i][1]
		s.player.place(eye + Vector3.UP * 0.05, atan2(-d.x, -d.z))
		s.world.focus = eye
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 500 or ((s.world._queue.size() or s.world._pending.size()) and Time.get_ticks_msec() - t < 9000):
			await tree.process_frame
		for f in s.find_children("*", "GPUParticles3D", true, false):
			f.visible = false
		for f: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			if f.mesh is QuadMesh:
				f.visible = false  # flammes : elles bougent seules
		var cam: Camera3D = tree.root.get_camera_3d()
		var fixed := Camera3D.new()
		s.add_child(fixed)
		fixed.global_transform = cam.global_transform
		fixed.fov = cam.fov
		fixed.near = cam.near
		fixed.far = cam.far
		fixed.current = true
		if a.size() > 3:
			# Témoin : deux plaques confondues, et un étai masqué à tort. Le test doit crier.
			for j in 2:
				var plate := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.6 + 0.2 * j, 0.4, 0.1)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = [Color.RED, Color.CYAN][j]
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				box.material = mat
				plate.mesh = box
				fixed.add_sibling(plate)
				plate.global_transform = fixed.global_transform * Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, 0, -1.2))
			var near_mm: MultiMeshInstance3D = s.world.chunks[s.world._focus_chunk].decor[0]
			near_mm.visibility_range_end = 0.01
		tree.paused = true
		RenderingServer.render_loop_enabled = true
		var A := await _shot(tree)
		fixed.global_position += Vector3(0.0006, 0.0006, 0.0006)
		var B := await _shot(tree)
		fixed.global_position += Vector3(0.0020, -0.0015, 0.0010)
		var B2 := await _shot(tree)
		fixed.global_position -= Vector3(0.0026, -0.0009, 0.0016)
		var hidden: Array = []
		for k: Vector3i in s.world.chunks:
			var node: Node3D = s.world.chunks[k].node
			if not node.visible:
				hidden.append(node)
				node.visible = true
		var far: Array = []
		for g: GeometryInstance3D in s.find_children("*", "GeometryInstance3D", true, false):
			if g.visibility_range_end > 0.0:
				far.append([g, g.visibility_range_end])
				g.visibility_range_end = 0.0
		var C := await _shot(tree)
		for node: Node3D in hidden:
			node.visible = false
		for e: Array in far:
			e[0].visibility_range_end = e[1]
		var fight := _diff(A, B, 10)
		var fight2 := _diff(A, B2, 10)
		if fight2[0] > fight[0]:
			fight = fight2
			B = B2
		var pop := _diff(A, C, 4)
		worst.fight = maxf(worst.fight, fight[0])
		worst.pop = maxf(worst.pop, pop[0])
		print("vue %02d : surfaces confondues %.2f %% (bloc %s), surgissement %.2f %% (bloc %s)" % [i, fight[0], fight[1], pop[0], pop[1]])
		if fight[0] > 0.10 or pop[0] > 0.15:
			bad += 1
			A.save_png("%s/f%s_%02d_A.png" % [a[1], a[0], i])
			(C if pop[0] > 0.15 else B).save_png("%s/f%s_%02d_%s.png" % [a[1], a[0], i, "C" if pop[0] > 0.15 else "B"])
		RenderingServer.render_loop_enabled = false
		tree.paused = false
		fixed.queue_free()
		cam.current = true
		await tree.process_frame
	print("strate %s : %d vues à revoir, pire %s" % [a[0], bad, worst])


func _shot(tree: SceneTree) -> Image:
	for i in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var im := tree.root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


## Part de l'image, en %, occupée par des blocs 8x8 dont au moins `need` pixels sur 16 sondés changent franchement.
## Un contour qui glisse ne remplit jamais un bloc ; deux surfaces confondues ou un objet qui surgit, si.
func _diff(x: Image, y: Image, need: int) -> Array:
	var p := x.get_data()
	var q := y.get_data()
	var w := x.get_width()
	var h := x.get_height()
	var blocks := {}
	for j in range(0, h, 2):
		for i in range(0, w, 2):
			var o := (j * w + i) * 3
			if absi(p[o] - q[o]) + absi(p[o + 1] - q[o + 1]) + absi(p[o + 2] - q[o + 2]) > 60:
				var b := Vector2i(i / 8, j / 8)
				blocks[b] = blocks.get(b, 0) + 1
	var hot := 0
	var top := Vector2i.ZERO
	var most := 0
	for b: Vector2i in blocks:
		if blocks[b] >= need:
			hot += 1
			if blocks[b] > most:
				most = blocks[b]
				top = b * 8
	return [100.0 * hot * 64.0 / (w * h), top]
