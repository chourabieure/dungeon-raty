extends SceneTree
## godot --headless --path . -s tests/bench_cave.gd : temps de génération par chunk + cohérence des 5 strates.
func _initialize() -> void:
	await process_frame
	var L: GDScript = load("res://src/cave/cave_layout.gd")
	for s in 5:
		var t0 := Time.get_ticks_usec()
		var l: Variant = L.new(s, 42)
		var t1 := Time.get_ticks_usec()
		var tris := 0
		var full := 0
		var ts := [0, 0, 0]
		var n := 0
		for k: Vector3i in l.by_chunk:
			var a := Time.get_ticks_usec()
			var d: PackedFloat32Array = l.density_block(k, l.make_noise(), [])
			var b := Time.get_ticks_usec()
			var m := ChunkMesher.build(d)
			var c := Time.get_ticks_usec()
			ChunkMesher.connectivity(d)
			ts[0] += b - a; ts[1] += c - b; ts[2] += Time.get_ticks_usec() - c
			n += 1
			tris += m.indices.size() / 3
			if m.indices.size(): full += 1
			if n >= 60: break
		print("strate %d: plan %.1f ms, salles %d, volumes %d, chunks %d, filons %d, monstres %d | densité %.1f maillage %.1f visibilité %.1f ms/chunk, %d tris/chunk" % [s, (t1 - t0) / 1000.0, l.rooms.size(), l.prims.size(), l.by_chunk.size(), l.ores.size(), l.mobs.size(), ts[0] / 1000.0 / n, ts[1] / 1000.0 / n, ts[2] / 1000.0 / n, tris / maxi(full, 1)])
	quit()
