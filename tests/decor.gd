extends Node
## Creuser ne doit pas déplacer les objets décoratifs éloignés du trou.
func _ready() -> void:
	var bad := 0; var far := 0
	for s in 5:
		var l := CaveLayout.new(s, 100 + s); var nz: FastNoiseLite = l.make_noise()
		var n := 0
		for k: Vector3i in l.by_chunk:
			var m0 := ChunkMesher.build(l.density_block(k, nz, []))
			if m0.is_empty() or m0.verts.is_empty(): continue
			var c: Vector3 = Vector3(k) * CaveLayout.CHUNK + m0.verts[m0.verts.size() / 2]
			var digs := [Vector4(c.x, c.y, c.z, 1.2)]
			var m1 := ChunkMesher.build(l.density_block(k, nz, digs))
			if m1.is_empty() or m1.verts.is_empty(): continue
			var a := _points(CaveDecor.place(l, k, m0, 1.0, []), k, c); var b := _points(CaveDecor.place(l, k, m1, 1.0, digs), k, c)
			far += a.size()
			for p: String in a: if not b.has(p): bad += 1; print(k, ' - ', p, ' d=', '%.2f' % a[p])
			for p: String in b: if not a.has(p): bad += 1; print(k, ' + ', p, ' d=', '%.2f' % b[p])
			n += 1
			if n >= 25: break
	print("objets éloignés ", far, ", déplacés ", bad)
	get_tree().quit(1 if bad or not far else 0)
func _points(d: Dictionary, k: Vector3i, c: Vector3) -> Dictionary:
	var o := {}
	for id: String in d:
		for t: Transform3D in d[id]:
			var p: Vector3 = t.origin
			if (Vector3(k) * CaveLayout.CHUNK + p).distance_to(c) > 3.0: o["%s %.2v" % [id, p]] = (Vector3(k) * CaveLayout.CHUNK + p).distance_to(c)
	return o
