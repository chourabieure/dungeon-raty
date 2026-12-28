class_name HubRock
extends Node3D
## La roche de l'atelier, maillée d'après les cases ouvertes du chantier (mêmes surface nets que la grotte).
## Une seule couche de chunks. Creuser une case ne recalcule que les chunks touchés, sur les threads.

## Bas du monde maillé : le sol des cases est exactement à y = 0.
const BASE_Y := -1.0
const PAD_CELLS := 3
const W := 35 + PAD_CELLS * 2
const D := 27 + PAD_CELLS * 2
## Seuil d'ouverture : un peu sous 0,5, pour des couloirs légèrement plus larges que leur case.
const SEUIL := 0.42
const LAYER := CaveLayout.VOX

var scene: ForgeScene
var chunks := {}
var material: ShaderMaterial
## Éclats creusés à coups de pioche, avant que la case ne cède. Locaux et purement visuels.
var _dents: Array[Vector4] = []
var _wear := {}
var _air := PackedFloat32Array()
var _high := PackedFloat32Array()
var _low := PackedFloat32Array()
var _tasks := {}
var _again := {}
var _done: Array = []
var _mutex := Mutex.new()
var _noise: FastNoiseLite


class Body extends StaticBody3D:
	var rock: HubRock
	func mine(at: Vector3, dir: Vector3) -> bool:
		return rock.strike(at, dir)


func _ready() -> void:
	material = CaveDecor.rock_material(0)
	_noise = _make_noise()
	refresh(true)


func _exit_tree() -> void:
	for k: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])


static func _make_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = 4172
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.11 * CaveLayout.VOX
	n.fractal_octaves = 3
	n.fractal_gain = 0.45
	return n


# --- Forme ------------------------------------------------------------------------------------------------------------

func _snapshot() -> void:
	var st: Dictionary = Game.chantier
	_air = PackedFloat32Array()
	_high = PackedFloat32Array()
	_low = PackedFloat32Array()
	_low.resize(W * D)
	_air.resize(W * D)
	_high.resize(W * D)
	for z in D:
		for x in W:
			var c := Vector2i(x + Chantier.X0 - PAD_CELLS, z + Chantier.Z0 - PAD_CELLS)
			var open := Chantier.is_open(st, c)
			_air[x + z * W] = 1.0 if open else 0.0
			_high[x + z * W] = Chantier.height(c) if open else 2.7
			_low[x + z * W] = Chantier.depth(c)


## (ouverture 0..1, hauteur de plafond, niveau du sol) au point (x, z), interpolés entre les centres de cases.
static func _mix(a: PackedFloat32Array, i: int, u: float, v: float) -> float:
	return lerpf(lerpf(a[i], a[i + 1], u), lerpf(a[i + W], a[i + W + 1], u), v)


static func _field(air: PackedFloat32Array, high: PackedFloat32Array, low: PackedFloat32Array, x: float, z: float) -> Vector3:
	var u := clampf(x / Chantier.CELL - Chantier.X0 + PAD_CELLS, 0.0, W - 1.001)
	var v := clampf(z / Chantier.CELL - Chantier.Z0 + PAD_CELLS, 0.0, D - 1.001)
	var i := int(u) + int(v) * W
	u -= floorf(u)
	v -= floorf(v)
	return Vector3(_mix(air, i, u, v), _mix(high, i, u, v), _mix(low, i, u, v))


static func _smax(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return maxf(a, b) + h * h * k * 0.25


## Densité en un point : < 0 = air. Même formule que _density, pour poser les choses contre les parois.
func sample(p: Vector3) -> float:
	var f := _field(_air, _high, _low, p.x, p.z)
	var n := _noise.get_noise_3dv(p / LAYER) * 2.0
	return maxf(_smax(_smax((SEUIL - f.x) * 2.4 + n * 0.3, p.y - f.y - n * 0.5, 1.0), f.z - p.y, 0.2), -9.0)


## Avance dans l'air jusqu'à la paroi. {} si rien.
func march(from: Vector3, dir: Vector3, limit := 7.0) -> Dictionary:
	var t := 0.0
	while t < limit:
		var p := from + dir * t
		var d := sample(p)
		if d > -0.02:
			var e := 0.25
			var g := Vector3(sample(p + Vector3(e, 0, 0)) - sample(p - Vector3(e, 0, 0)), sample(p + Vector3(0, e, 0)) - sample(p - Vector3(0, e, 0)), sample(p + Vector3(0, 0, e)) - sample(p - Vector3(0, 0, e)))
			return {"pos": p, "normal": -g.normalized()}
		t += maxf(0.06, -d * 0.45)
	return {}


static func _density(key: Vector2i, air: PackedFloat32Array, high: PackedFloat32Array, low: PackedFloat32Array, dents: Array, noise: FastNoiseLite) -> PackedFloat32Array:
	const S := CaveLayout.S
	var out := PackedFloat32Array()
	out.resize(S * S * S)
	var base := Vector3i(key.x * CaveLayout.N - CaveLayout.PAD, roundi(BASE_Y / LAYER) - CaveLayout.PAD, key.y * CaveLayout.N - CaveLayout.PAD)
	noise.offset = Vector3(base)
	var images := noise.get_image_3d(S, S, S, false, false)
	for z in S:
		var layer := images[z].get_data()
		for x in S:
			var f := _field(air, high, low, (base.x + x) * LAYER, (base.z + z) * LAYER)
			var wall := (SEUIL - f.x) * 2.4
			var i := x + z * S * S
			if wall > 0.75:
				for y in S:
					out[i] = minf(wall, 1.5)
					i += S
				continue
			for y in S:
				var n := (layer[x + y * S] - 127.5) * 0.0157
				var h := (base.y + y) * LAYER
				var a := wall + n * 0.3
				var b := h - f.y - n * 0.5
				var k := maxf(1.0 - absf(a - b), 0.0)
				a = maxf(a, b) + k * k * 0.25
				k = maxf(0.2 + minf(0.0, -absf(a + h - f.z)), 0.0) * 5.0
				out[i] = clampf(maxf(a, f.z - h) + k * k * 0.05, -1.5, 1.5)
				i += S
	var org := Vector3(base) * LAYER
	for dent: Vector4 in dents:
		var ctr := Vector3(dent.x, dent.y, dent.z)
		var reach := Vector3.ONE * (dent.w + 1.0)
		var lo := Vector3i(((ctr - reach - org) / LAYER).ceil()).clampi(0, S)
		var hi := Vector3i(((ctr + reach - org) / LAYER).floor()).clampi(-1, S - 1)
		for z in range(lo.z, hi.z + 1):
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var p := org + Vector3(x, y, z) * LAYER
					var i := x + y * S + z * S * S
					out[i] = minf(out[i], maxf(p.distance_to(ctr) - dent.w, -p.y))
	return out


# --- Chunks -----------------------------------------------------------------------------------------------------------

## Recalcule tout ce qui a changé depuis la dernière fois. `now` : attend le résultat (entrée dans la scène).
func refresh(now := false) -> void:
	var old := _air
	_snapshot()
	var dirty := {}
	for z in range(1, D - 1):
		for x in range(1, W - 1):
			var i := x + z * W
			if (old.is_empty() and _air[i] > 0.0) or (not old.is_empty() and old[i] != _air[i]):
				var c := Vector2i(x + Chantier.X0 - PAD_CELLS, z + Chantier.Z0 - PAD_CELLS)
				_touch(dirty, Vector2(c) * Chantier.CELL, Chantier.CELL * 1.6)
	for k: Vector2i in dirty:
		_start(k)
	if now:
		while not _tasks.is_empty():
			for k: Vector2i in _tasks.keys():
				WorkerThreadPool.wait_for_task_completion(_tasks[k])
				_tasks.erase(k)
			_collect()


static func _touch(dirty: Dictionary, p: Vector2, r: float) -> void:
	var lo := Vector2i(((p - Vector2.ONE * r) / CaveLayout.CHUNK).floor())
	var hi := Vector2i(((p + Vector2.ONE * r) / CaveLayout.CHUNK).floor())
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			dirty[Vector2i(x, z)] = true


func _start(k: Vector2i) -> void:
	if _tasks.has(k):
		_again[k] = true
		return
	_tasks[k] = WorkerThreadPool.add_task(_work.bind(k, _air, _high, _low, _dents.duplicate()), true, "atelier")


func _work(k: Vector2i, air: PackedFloat32Array, high: PackedFloat32Array, low: PackedFloat32Array, dents: Array) -> void:
	var m := ChunkMesher.build(_density(k, air, high, low, dents, _make_noise()))
	var mesh: ArrayMesh = null
	var shape: ConcavePolygonShape3D = null
	if not m.indices.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m.verts
		arr[Mesh.ARRAY_NORMAL] = m.normals
		arr[Mesh.ARRAY_COLOR] = m.colors
		arr[Mesh.ARRAY_INDEX] = m.indices
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(m.faces)
	_mutex.lock()
	_done.append([k, mesh, shape])
	_mutex.unlock()


func _process(_d: float) -> void:
	if _tasks.is_empty():
		return
	for k: Vector2i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[k]):
			WorkerThreadPool.wait_for_task_completion(_tasks[k])
			_tasks.erase(k)
	_collect()


func _collect() -> void:
	_mutex.lock()
	var done := _done
	_done = []
	_mutex.unlock()
	for e: Array in done:
		_apply(e[0], e[1], e[2])
		if _again.erase(e[0]):
			_start(e[0])


func busy() -> bool:
	return not _tasks.is_empty()


func _apply(k: Vector2i, mesh: ArrayMesh, shape: ConcavePolygonShape3D) -> void:
	if not chunks.has(k):
		var n := MeshInstance3D.new()
		n.position = Vector3(k.x * CaveLayout.CHUNK, BASE_Y, k.y * CaveLayout.CHUNK)
		n.material_override = material
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(n)
		var b := Body.new()
		b.rock = self
		b.collision_layer = 1
		b.collision_mask = 0
		b.add_to_group("roche")
		b.add_child(CollisionShape3D.new())
		n.add_child(b)
		chunks[k] = n
	var mi: MeshInstance3D = chunks[k]
	mi.mesh = mesh
	(mi.get_child(0).get_child(0) as CollisionShape3D).shape = shape


# --- Pioche -----------------------------------------------------------------------------------------------------------

## Case de roche visée par un coup porté en `at` dans la direction `dir`.
func target(at: Vector3, dir: Vector3) -> Variant:
	var st: Dictionary = Game.chantier
	var flat := Vector3(dir.x, 0, dir.z)
	for t: float in [0.25, 0.6, 1.0, 1.4]:
		var c := Chantier.cell_at(at + flat * t)
		if not Chantier.is_open(st, c):
			return c
	return null


func strike(at: Vector3, dir: Vector3) -> bool:
	var pick := int(Game.stat("pioche"))
	var c: Variant = target(at, dir)
	if at.y < 0.12 or c == null:
		Fx.burst("etincelle", at, Vector3.UP, Color(1, 0.8, 0.4))
		Sfx.at("tinte", at, -8.0)
		return false
	var why := Chantier.can_dig(Game.chantier, c, pick)
	if why:
		Fx.burst("etincelle", at, -dir, Color(1, 0.7, 0.3))
		Sfx.at("tinte", at, 0.0, 0.7)
		Events.toast.emit(why, UiTheme.BAD)
		return false
	_wear[c] = _wear.get(c, 0.0) + (1.0 + 0.45 * (pick - Chantier.hardness(c))) / (3.0 + Chantier.hardness(c))
	var vein := Chantier.pocket(c)
	Fx.burst("roche", at, -dir, Color(0.5, 0.48, 0.45))
	if vein:
		Fx.burst("eclat", at, -dir, Color(1.0, 0.85, 0.5))
	Sfx.at("roche", at, -2.0, 1.0 + 0.12 * _wear[c])
	Events.noise_made.emit(at, 9.0)
	if _wear[c] < 0.99:
		_dents.append(Vector4(at.x, at.y, at.z, 0.42 + 0.05 * pick))
		var dirty := {}
		_touch(dirty, Vector2(at.x, at.z), 1.6)
		for k: Vector2i in dirty:
			_start(k)
		return false
	_wear.erase(c)
	Fx.burst("poussiere", at, -dir, Color(0.55, 0.52, 0.5))
	Sfx.at("filon_casse", at, 0.0, 0.8)
	Events.shake.emit(0.3)
	Game.chantier_do({"do": "dig", "x": c.x, "z": c.y, "pick": pick}, func(res: Variant) -> void:
		if res is Dictionary and res.get("ok", false):
			ForgeScene.announce(res.got))
	return true
