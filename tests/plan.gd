extends Node
## Mise en scène des grottes : déterministe, posée au sol, hors de la roche et des couloirs, et la grotte reste traversable avec les objets solides.
func _ready() -> void:
	var bad := 0
	var count := {}
	var solid := 0
	for s in 5:
		CaveDecor.prepare(s)
		for g in 6:
			var sd := 100 + g * 5 + s
			var l := CaveLayout.new(s, sd)
			var plan := CavePlan.of(l)
			var twin := CavePlan.new()
			twin._build(CaveLayout.new(s, sd))
			if var_to_str(plan.by_chunk) != var_to_str(twin.by_chunk):
				bad += 1
				print("KO non déterministe ", s, " ", sd)
			var boxes: Array = []
			for k: Vector3i in plan.by_chunk:
				for e: Array in plan.by_chunk[k]:
					count[e[0]] = count.get(e[0], 0) + 1
					var t: Transform3D = e[1]
					if not l.by_chunk.has(k):
						bad += 1
						print("KO chunk vide ", e[0], " ", k)
					if e[0] not in CavePlan.SOLID:
						continue
					solid += 1
					for x: AABB in CaveDecor._boxes[e[0]]:
						boxes.append([t.affine_inverse(), x])
					if e[0] == "etai":
						continue
					var b: AABB = CaveDecor._boxes[e[0]][0]
					var gap := t.origin.y - plan.ground(t.origin).y
					# Un wagonnet repose sur ses rails ; un gros rocher s'enfonce dans la pente.
					if gap > (0.17 if e[0] == "wagonnet" else 0.12) or gap < -0.45:
						bad += 1
						print("KO %s flotte ou s'enfonce : %.2f m (strate %d graine %d)" % [e[0], gap, s, sd])
					if l.sample(t * Vector3(0, minf(b.size.y, 1.2) * 0.6 + b.position.y, 0)) > 0.0:
						bad += 1
						print("KO %s dans la roche (strate %d graine %d)" % [e[0], s, sd])
			for k: Vector3i in plan.by_chunk:
				bad += _outward(CaveDecor.solids(l, k, []), "strate %d graine %d" % [s, sd])
			var lost := _reach(l, boxes)
			if lost != "":
				bad += 1
				print("KO strate %d graine %d : %s" % [s, sd, lost])
	print("pièces posées ", count)
	print("mise en scène : 30 grottes, %d objets solides, %d défauts" % [solid, bad])
	get_tree().quit(1 if bad or not solid else 0)


## Les triangles de collision regardent vers l'extérieur de leur boîte (12 par boîte), sinon on la traverse.
func _outward(f: PackedVector3Array, where: String) -> int:
	for i in range(0, f.size(), 36):
		var c := Vector3.ZERO
		for j in 36:
			c += f[i + j] / 36.0
		for j in range(i, i + 36, 3):
			var n := (f[j + 2] - f[j]).cross(f[j + 1] - f[j])
			if n.dot(f[j] - c) <= 0.0:
				print("KO boîte retournée, ", where)
				return 1
	return 0


## Parcours au pas de 0,5 m d'un joueur de 0,35 m de rayon.
func _reach(l: CaveLayout, boxes: Array) -> String:
	var seen := {}
	var first := Vector3i((l.start / 0.5).round())
	var q: Array[Vector3i] = [first]
	seen[first] = true
	var h := 0
	while h < q.size():
		var c := q[h]
		h += 1
		for d in ChunkMesher.DIRS:
			var n := c + d
			if seen.has(n):
				continue
			seen[n] = true
			var w := Vector3(n) * 0.5 + Vector3.UP * 0.5
			if l.sample(w) > -0.2:
				continue
			var free := true
			for b: Array in boxes:
				if (b[1] as AABB).grow(0.35).has_point(b[0] * w):
					free = false
					break
			if free:
				q.append(n)
	var out := ""
	for t: Array in [["sortie", l.exit], ["camp", l.camp + Vector3(1.0, 0, 0)]]:
		if not seen.has(Vector3i((t[1] / 0.5).round())):
			out += t[0] + " inaccessible "
	for o in l.ores:
		var c := Vector3i(((o.pos + o.normal * 0.6) / 0.5).round())
		var ok := false
		for x in range(-2, 3):
			for y in range(-2, 3):
				for z in range(-2, 3):
					ok = ok or seen.has(c + Vector3i(x, y, z))
		if not ok:
			out += "filon isolé "
	return out
