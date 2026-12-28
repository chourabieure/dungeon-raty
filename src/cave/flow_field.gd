class_name FlowField
extends RefCounted
## Un seul parcours en largeur partagé par tous les monstres : coût constant, qu'il y en ait 2 ou 50.
## Cellules de 1 m, calculé sur un thread à partir d'un instantané des densités.

const CELL := 1.0
const RADIUS := 16
const LIMIT := 5000

var dist := {}


static func cell_of(p: Vector3) -> Vector3i:
	return Vector3i(p.floor())


static func solid(blocks: Dictionary, c: Vector3i) -> bool:
	# Centre de la cellule = voxel (2x+1).
	var v := c * 2 + Vector3i.ONE
	var ch := Vector3i(v.x >> 4, v.y >> 4, v.z >> 4)
	var b: PackedFloat32Array = blocks.get(ch, PackedFloat32Array())
	if b.is_empty():
		return true
	var l := v - ch * 16
	return b[l.x + 2 + (l.y + 2) * CaveLayout.S + (l.z + 2) * CaveLayout.S * CaveLayout.S] > -0.12


static func compute(blocks: Dictionary, from: Vector3) -> FlowField:
	var f := FlowField.new()
	var origin := cell_of(from)
	if solid(blocks, origin):
		origin += Vector3i.UP
	var queue: Array[Vector3i] = [origin]
	f.dist[origin] = 0
	var head := 0
	while head < queue.size() and head < LIMIT:
		var c := queue[head]
		head += 1
		var nd: int = f.dist[c] + 1
		for dir in ChunkMesher.DIRS:
			var n := c + dir
			if f.dist.has(n) or absi(n.x - origin.x) > RADIUS or absi(n.z - origin.z) > RADIUS or absi(n.y - origin.y) > 8:
				continue
			if solid(blocks, n):
				continue
			f.dist[n] = nd
			queue.append(n)
	return f


## Direction à suivre depuis p vers le joueur, ou ZERO si inconnu. Diagonales autorisées pour lisser.
func direction(p: Vector3) -> Vector3:
	var c := cell_of(p)
	var here: int = dist.get(c, 9999)
	if here == 9999:
		c += Vector3i.UP
		here = dist.get(c, 9999)
		if here == 9999:
			return Vector3.ZERO
	var acc := Vector3.ZERO
	for z in range(-1, 2):
		for y in range(-1, 2):
			for x in range(-1, 2):
				var n := c + Vector3i(x, y, z)
				var nd: int = dist.get(n, 9999)
				if nd < here:
					acc += (Vector3(n) + Vector3.ONE * 0.5 - p).normalized() * float(here - nd)
	return acc.normalized()
