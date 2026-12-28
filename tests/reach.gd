extends SceneTree
## Chaque strate, plusieurs graines : la sortie, le camp et les filons sont-ils atteignables depuis le départ ?
func _initialize() -> void:
	await process_frame
	var jobs := []; var res := []; res.resize(40)
	for i in 40:
		jobs.append(WorkerThreadPool.add_task(func() -> void: res[i] = _one(i % 5, 100 + i)))
	for j: int in jobs: WorkerThreadPool.wait_for_task_completion(j)
	var bad := 0
	for r: Variant in res:
		if r != "": bad += 1; print(r)
	print("grottes testées 40, en échec ", bad); quit(1 if bad else 0)
func _one(s: int, sd: int) -> String:
	var l: Variant = CaveLayout.new(s, sd); var blocks := {}; var nz: FastNoiseLite = l.make_noise()
	for k: Vector3i in l.by_chunk: blocks[k] = l.density_block(k, nz, [])
	var seen := {}; var q: Array[Vector3i] = [FlowField.cell_of(l.start + Vector3.UP * 0.8)]; seen[q[0]] = true; var h := 0
	while h < q.size():
		var c := q[h]; h += 1
		for d in ChunkMesher.DIRS:
			var n := c + d
			if not seen.has(n) and not FlowField.solid(blocks, n): seen[n] = true; q.append(n)
	var out := ""
	for t: Array in [["sortie", l.exit], ["camp", l.camp]]:
		if not seen.has(FlowField.cell_of(t[1] + Vector3.UP * 0.8)): out += " %s inaccessible" % t[0]
	var lost := 0
	for o: Dictionary in l.ores:
		var f := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					if seen.has(FlowField.cell_of(o.pos) + Vector3i(dx, dy, dz)): f = true
		if not f: lost += 1
	if lost: out += " %d/%d filons isolés" % [lost, l.ores.size()]
	return "strate %d graine %d :%s" % [s, sd, out] if out else ""
