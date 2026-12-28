class_name ChunkMesher
extends RefCounted
## Surface Nets : transforme un bloc de densité en maillage lissé. Purement fonctionnel, tourne sur les threads.
## Les sommets d'une bordure sont calculés à l'identique par les deux chunks voisins => aucune couture.

const S := CaveLayout.S
const N := CaveLayout.N
const PAD := CaveLayout.PAD
const VOX := CaveLayout.VOX
const SX := 1
const SY := S
const SZ := S * S

## Ouverture entre faces d'un chunk : -X +X -Y +Y -Z +Z
const DIRS: Array[Vector3i] = [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1)]


## Renvoie {verts, normals, colors, indices, faces}. Positions relatives au coin du chunk. `indices` vide = rien à afficher.
static func build(d: PackedFloat32Array) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	var ids := PackedInt32Array()
	ids.resize(S * S * S)
	ids.fill(-1)
	for z in range(PAD - 1, PAD + N):
		for y in range(PAD - 1, PAD + N):
			var i := PAD - 1 + y * SY + z * SZ
			for x in range(PAD - 1, PAD + N):
				var d0 := d[i]
				var d1 := d[i + 1]
				var d2 := d[i + SY]
				var d3 := d[i + SY + 1]
				var d4 := d[i + SZ]
				var d5 := d[i + SZ + 1]
				var d6 := d[i + SZ + SY]
				var d7 := d[i + SZ + SY + 1]
				var mask := int(d0 < 0.0) + int(d1 < 0.0) + int(d2 < 0.0) + int(d3 < 0.0) + int(d4 < 0.0) + int(d5 < 0.0) + int(d6 < 0.0) + int(d7 < 0.0)
				if mask != 0 and mask != 8:
					var p := Vector3.ZERO
					var c := 0.0
					if (d0 < 0.0) != (d1 < 0.0): p += Vector3(d0 / (d0 - d1), 0, 0); c += 1.0
					if (d2 < 0.0) != (d3 < 0.0): p += Vector3(d2 / (d2 - d3), 1, 0); c += 1.0
					if (d4 < 0.0) != (d5 < 0.0): p += Vector3(d4 / (d4 - d5), 0, 1); c += 1.0
					if (d6 < 0.0) != (d7 < 0.0): p += Vector3(d6 / (d6 - d7), 1, 1); c += 1.0
					if (d0 < 0.0) != (d2 < 0.0): p += Vector3(0, d0 / (d0 - d2), 0); c += 1.0
					if (d1 < 0.0) != (d3 < 0.0): p += Vector3(1, d1 / (d1 - d3), 0); c += 1.0
					if (d4 < 0.0) != (d6 < 0.0): p += Vector3(0, d4 / (d4 - d6), 1); c += 1.0
					if (d5 < 0.0) != (d7 < 0.0): p += Vector3(1, d5 / (d5 - d7), 1); c += 1.0
					if (d0 < 0.0) != (d4 < 0.0): p += Vector3(0, 0, d0 / (d0 - d4)); c += 1.0
					if (d1 < 0.0) != (d5 < 0.0): p += Vector3(1, 0, d1 / (d1 - d5)); c += 1.0
					if (d2 < 0.0) != (d6 < 0.0): p += Vector3(0, 1, d2 / (d2 - d6)); c += 1.0
					if (d3 < 0.0) != (d7 < 0.0): p += Vector3(1, 1, d3 / (d3 - d7)); c += 1.0
					p /= c
					var g := Vector3(
						lerpf(lerpf(d1 - d0, d3 - d2, p.y), lerpf(d5 - d4, d7 - d6, p.y), p.z),
						lerpf(lerpf(d2 - d0, d3 - d1, p.x), lerpf(d6 - d4, d7 - d5, p.x), p.z),
						lerpf(lerpf(d4 - d0, d5 - d1, p.x), lerpf(d6 - d2, d7 - d3, p.x), p.y))
					var nrm := -g.normalized()
					# Occlusion ambiante cuite au sommet : la roche est-elle proche dans la direction de la normale ?
					var q := Vector3(x, y, z) + p + nrm
					var qi := clampi(roundi(q.x), 0, S - 1) + clampi(roundi(q.y), 0, S - 1) * SY + clampi(roundi(q.z), 0, S - 1) * SZ
					var ao := clampf(0.35 - d[qi] * 1.5, 0.12, 1.0)
					ids[i] = verts.size()
					verts.append((Vector3(x - PAD, y - PAD, z - PAD) + p) * VOX)
					normals.append(nrm)
					colors.append(Color(ao, 0, 0, 1))
				i += 1
	if verts.is_empty():
		return {"verts": verts, "normals": normals, "colors": colors, "indices": indices, "faces": faces}
	for z in range(PAD, PAD + N):
		for y in range(PAD, PAD + N):
			var i := PAD + y * SY + z * SZ
			for x in range(PAD, PAD + N):
				var a := d[i] < 0.0
				if a != (d[i + SX] < 0.0):
					_quad(indices, ids[i - SY - SZ], ids[i - SZ], ids[i], ids[i - SY], a)
				if a != (d[i + SY] < 0.0):
					_quad(indices, ids[i - SX - SZ], ids[i - SX], ids[i], ids[i - SZ], a)
				if a != (d[i + SZ] < 0.0):
					_quad(indices, ids[i - SX - SY], ids[i - SY], ids[i], ids[i - SX], a)
				i += 1
	faces.resize(indices.size())
	for i in indices.size():
		faces[i] = verts[indices[i]]
	return {"verts": verts, "normals": normals, "colors": colors, "indices": indices, "faces": faces}


static func _quad(out: PackedInt32Array, a: int, b: int, c: int, d: int, flip: bool) -> void:
	if flip:
		out.append(a); out.append(b); out.append(c)
		out.append(a); out.append(c); out.append(d)
	else:
		out.append(a); out.append(c); out.append(b)
		out.append(a); out.append(d); out.append(c)


## Connectivité face-à-face (visibilité façon Minecraft) : 6 masques de 6 bits.
## Bit j de conn[i] = on peut traverser le chunk en entrant par la face i et en sortant par la face j.
static func connectivity(d: PackedFloat32Array) -> PackedByteArray:
	const M := 8
	var air := PackedByteArray()
	air.resize(M * M * M)
	var count := 0
	for z in M:
		for y in M:
			for x in M:
				var i := PAD + x * 2 + (PAD + y * 2) * SY + (PAD + z * 2) * SZ
				# Conservateur : ouvert dès qu'un des 8 voxels est de l'air.
				if minf(minf(minf(d[i], d[i + 1]), minf(d[i + SY], d[i + SY + 1])), minf(minf(d[i + SZ], d[i + SZ + 1]), minf(d[i + SZ + SY], d[i + SZ + SY + 1]))) < 0.15:
					air[x + y * M + z * M * M] = 1
					count += 1
	var conn := PackedByteArray([0, 0, 0, 0, 0, 0])
	if count == 0:
		return conn
	if count == M * M * M:
		conn.fill(63)
		return conn
	var stack := PackedInt32Array()
	for s in M * M * M:
		if air[s] != 1:
			continue
		var mask := 0
		air[s] = 2
		stack.append(s)
		while not stack.is_empty():
			var i := stack[-1]
			stack.resize(stack.size() - 1)
			var x := i % M
			var y := (i / M) % M
			var z := i / (M * M)
			if x == 0: mask |= 1
			elif air[i - 1] == 1: air[i - 1] = 2; stack.append(i - 1)
			if x == M - 1: mask |= 2
			elif air[i + 1] == 1: air[i + 1] = 2; stack.append(i + 1)
			if y == 0: mask |= 4
			elif air[i - M] == 1: air[i - M] = 2; stack.append(i - M)
			if y == M - 1: mask |= 8
			elif air[i + M] == 1: air[i + M] = 2; stack.append(i + M)
			if z == 0: mask |= 16
			elif air[i - M * M] == 1: air[i - M * M] = 2; stack.append(i - M * M)
			if z == M - 1: mask |= 32
			elif air[i + M * M] == 1: air[i + M * M] = 2; stack.append(i + M * M)
		for f in 6:
			if mask & (1 << f):
				conn[f] |= mask
	return conn
