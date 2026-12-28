extends SceneTree
## Relevé de performances, à lancer sur une vraie machine :   godot --path . -s tests/perf.gd
## Options après `--` : --quality=N (préréglage du parcours), --vues (sans le parcours), strate (0 à 4).
## Sans écran (--headless --fixed-fps 60) : seul le coût processeur du parcours est mesuré.
## Rejoue toujours le même trajet, puis compare les préréglages et coupe chaque effet un par un depuis une vue fixe.
## Le rapport est affiché, copié dans le presse-papiers et enregistré dans user://perf.txt.

const SPEED := 6.0
var out := PackedStringArray()
var scene: Variant
var headless := DisplayServer.get_name() == "headless"


func say(s: String) -> void:
	out.append(s)
	print(s)


static func pct(a: Array, p: float) -> float:
	var b := a.duplicate()
	b.sort()
	return b[mini(int(b.size() * p), b.size() - 1)] if b else 0.0


static func mean(a: Array) -> float:
	return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxf(a.size(), 1.0)


func _initialize() -> void:
	await process_frame
	var a := Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return not x.begins_with("--"))
	var stratum := clampi(int(a[0]), 0, 4) if a else 1
	var game: Node = root.get_node("Game")
	var st: Node = root.get_node("Settings")
	game.persist = false
	game.seed_base = 42
	game.day = 1
	st.vsync = false
	st.fullscreen = false
	st.apply()
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var v := Engine.get_version_info()
	say("Dungeon Raty | Godot %s | %s | %d coeurs | %s" % [v.string, OS.get_processor_name(), OS.get_processor_count(), OS.get_name()])
	if not headless:
		say("GPU %s | %s | fenêtre %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), root.size])
	scene = load("res://src/cave/cave_scene.gd").new()
	scene.setup(stratum)
	root.add_child(scene)
	for m in get_nodes_in_group("monstre"):
		m.set_physics_process(false)
	await scene.world.ready_around
	scene.player.freeze(true)
	scene.player.set_physics_process(false)
	if not OS.get_cmdline_user_args().has("--vues"):
		await _walk(st, stratum)
	if not headless:
		await _views(st)
	var f := FileAccess.open("user://perf.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	if not headless:
		DisplayServer.clipboard_set("\n".join(out))
		print("\n-> Rapport copié dans le presse-papiers, et enregistré ici : ", ProjectSettings.globalize_path("user://perf.txt"))
	scene.queue_free()
	await process_frame
	quit()


func _path() -> PackedVector3Array:
	var l: Variant = scene.world.layout
	var pts := PackedVector3Array([l.start + Vector3.UP])
	for i in range(1, l.rooms.size()):
		var r: Dictionary = l.rooms[i]
		if r.kind == "filon":
			break
		for k in range(1, l.prims.size()):
			var q: Variant = l.prims[k]
			if q.type == 1 and q.b.distance_to(r.floor) < q.r.x and l.prims[k - 1].a.distance_to(l.rooms[r.from].floor) < 2.0:
				pts.append(q.a)
				break
		pts.append(r.floor + Vector3.UP)
	return pts


func _walk(st: Node, stratum: int) -> void:
	var pts := _path()
	var p: Variant = scene.player
	var wall := []
	var gpu := []
	var draw := []
	var world_us := []
	var seen := []
	var phys := []
	var pos := pts[0]
	var i := 1
	var yaw := 0.0
	var world: Node = scene.world
	world.set_process(false)
	var last := Time.get_ticks_usec()
	var n := 0
	while i < pts.size():
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := 1.0 / 60.0 if headless else minf((now - last) / 1e6, 0.05)
		n += 1
		if n > 30:
			wall.append((now - last) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			draw.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			seen.append(world.stats.visible)
			phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		last = now
		var to := pts[i] - pos
		if to.length() < 0.4:
			i += 1
			continue
		pos += to.normalized() * minf(SPEED * dt, to.length())
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * dt))
		p.place(pos - Vector3.UP, yaw)
		world.focus = pos
		var t := Time.get_ticks_usec()
		world._process(dt)
		world_us.append((Time.get_ticks_usec() - t) / 1000.0)
	world.set_process(true)
	say("\nParcours strate %d, qualité %s, %d images" % [stratum, st.QUALITY_NAMES[st.quality], wall.size()])
	say("  image      moy %.2f ms | 99%% %.2f | pire %.2f | %d i/s" % [mean(wall), pct(wall, 0.99), wall.max(), 1000.0 / mean(wall)])
	if not headless:
		say("  GPU        moy %.2f ms | 99%% %.2f | pire %.2f" % [mean(gpu), pct(gpu, 0.99), gpu.max()])
		say("  draw calls moy %d | pire %d" % [mean(draw), draw.max()])
	say("  streaming  moy %.3f ms | 99%% %.2f | pire %.2f (thread principal)" % [mean(world_us), pct(world_us, 0.99), world_us.max()])
	say("  physique   pire %.2f ms | chunks visibles moy %d, pire %d | génération %.1f ms/chunk" % [phys.max(), mean(seen), seen.max(), world.stats.gen_us / 1000.0])


func _sample(label: String, secs := 1.2) -> void:
	# Rendu logiciel (sans GPU) : quelques images suffisent, elles durent près d'une seconde chacune.
	var soft := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU
	for i in 3 if soft else 12:
		await process_frame
	var g := []
	var w := []
	var dc := []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < secs * 1e6 or g.size() < 5:
		await process_frame
		var now := Time.get_ticks_usec()
		w.append((now - last) / 1000.0)
		dc.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		last = now
		g.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	say("  %-26s GPU %6.2f ms | image %6.2f ms | %4d draw calls | %6d triangles" % [label, pct(g, 0.5), pct(w, 0.5), mean(dc), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _views(st: Node) -> void:
	# Vue fixe : le camp allumé, la scène la plus chargée en lumières.
	var l: Variant = scene.world.layout
	var r: Dictionary = l.rooms.filter(func(x: Dictionary) -> bool: return x.kind == "camp")[0]
	var d: Vector3 = l.rooms[r.from].floor - r.floor
	d = Vector3(d.x, 0, d.z).normalized()
	scene.player.place(l.ground(r.floor - d * 2.7) + Vector3.UP * 0.1, atan2(-d.x, -d.z))
	for c in scene.get_children():
		if c.has_method("light_up"):
			c.light_up()
	var q0: int = st.quality
	say("\nPréréglages, vue du camp")
	for q in 4:
		st.quality = q
		st.apply()
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 900:
			await process_frame
		await _sample(st.QUALITY_NAMES[q])
	st.quality = q0
	st.apply()
	var t2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t2 < 900:
		await process_frame
	say("\nCe que coûte chaque effet (qualité %s, l'écart avec la première ligne)" % st.QUALITY_NAMES[q0])
	await _sample("tout allumé")
	var e: Environment = scene.env
	if e.volumetric_fog_enabled:
		e.volumetric_fog_enabled = false
		await _sample("sans brouillard volum.")
		e.volumetric_fog_enabled = true
	e.glow_enabled = false
	await _sample("sans halo")
	e.glow_enabled = true
	var aa := root.screen_space_aa
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	await _sample("sans anticrénelage")
	root.screen_space_aa = aa
	var ink: MeshInstance3D = scene.player.cam.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)[0]
	ink.visible = false
	await _sample("sans trait d'encre")
	ink.visible = true
	var lights: Array = scene.find_children("*", "Light3D", true, false)
	var bud: Array = scene.get_children().filter(func(n: Node) -> bool: return "visible_test" in n)
	for b: Node in bud:
		b.set_process(false)
	var was: Array = lights.map(func(x: Light3D) -> Array: return [x.shadow_enabled, x.visible])
	for x: Light3D in lights:
		x.shadow_enabled = false
	await _sample("sans ombres")
	for x: Light3D in lights:
		x.visible = false
	await _sample("sans lampes ni ombres")
	for i in lights.size():
		lights[i].shadow_enabled = was[i][0]
		lights[i].visible = was[i][1]
	for b: Node in bud:
		b.set_process(true)
	scene.world.set_process(false)
	var hidden := []
	for n: Node in scene.find_children("*", "GeometryInstance3D", true, false):
		if n != ink and n.visible and not (n is MeshInstance3D and n.material_override == scene.world.material):
			n.visible = false
			hidden.append(n)
	await _sample("roche seule")
	for n: Node3D in hidden:
		n.visible = true
	scene.world.set_process(true)
	var s0 := root.scaling_3d_scale
	root.scaling_3d_scale = s0 * 0.5
	await _sample("résolution 3D / 2")
	root.scaling_3d_scale = s0
