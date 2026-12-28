class_name CaveWorld
extends Node3D
## Streaming de la grotte. Rôle : générer, afficher, masquer et creuser les chunks autour du joueur.
##
## 1. Génération + maillage + décor sur WorkerThreadPool (le thread principal ne fait que brancher le résultat).
## 2. Visibilité par graphe de chunks : on parcourt l'air depuis la caméra, tout ce qui est derrière la roche
##    est masqué avant même le frustum culling. Dans une grotte, c'est l'essentiel du gain.
## 3. Collisions seulement à proximité ; budget en µs par image pour l'intégration.

signal ready_around

const MAX_JOBS := 4
const APPLY_BUDGET_US := 2500
const COLLIDE_RANGE := 2

class Chunk:
	var key: Vector3i
	var density: PackedFloat32Array
	var conn: PackedByteArray
	var node: Node3D
	var mesh: MeshInstance3D
	var decor: Array[MultiMeshInstance3D] = []
	var body: StaticBody3D
	var faces: PackedVector3Array
	var version := 0

class Job:
	var key: Vector3i
	var version: int
	var density: PackedFloat32Array
	var conn: PackedByteArray
	var mesh: ArrayMesh
	var faces: PackedVector3Array
	var decor := {}
	var gen_us := 0

var layout: CaveLayout
var chunks := {}
var focus := Vector3.ZERO
var material: Material
var flow := FlowField.new()
var stats := {"visible": 0, "loaded": 0, "gen_us": 0, "jobs": 0, "applied": 0}

var _digs := {}
var _versions := {}
var _pending := {}
var _tasks := {}
var _queue: Array[Vector3i] = []
var _done: Array[Job] = []
var _mutex := Mutex.new()
var _focus_chunk := Vector3i(9999, 0, 0)
var _vis_dirty := true
var _announced := false
var _view := 5
var _decor_scale := 1.0
var _flow_task := -1
var _flow_next: FlowField
var _flow_cd := 0.0
var _flow_cell := Vector3i(9999, 0, 0)


func setup(index: int, seed_value: int) -> void:
	layout = CaveLayout.new(index, seed_value)
	focus = layout.start
	material = CaveDecor.rock_material(index)
	CaveDecor.prepare(index)
	_read_settings()
	Events.settings_changed.connect(_read_settings)


func _read_settings() -> void:
	_view = Settings.preset().view
	_decor_scale = Settings.preset().decor
	_focus_chunk = Vector3i(9999, 0, 0)


func _exit_tree() -> void:
	for k: Vector3i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
	if _flow_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_flow_task)


func _process(delta: float) -> void:
	if layout == null:
		return
	var c := CaveLayout.chunk_of(focus)
	if c != _focus_chunk:
		_focus_chunk = c
		_vis_dirty = true
		_restream()
	_pump_jobs()
	_apply_done()
	if _vis_dirty:
		_vis_dirty = false
		_update_visibility()
	_update_flow(delta)


func _restream() -> void:
	_queue.clear()
	var vy := mini(_view, 3)
	for k: Vector3i in layout.by_chunk:
		var d := k - _focus_chunk
		if absi(d.x) <= _view and absi(d.z) <= _view and absi(d.y) <= vy and not chunks.has(k) and not _pending.has(k):
			_queue.append(k)
	var f := _focus_chunk
	_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return (a - f).length_squared() > (b - f).length_squared())
	for k: Vector3i in chunks.keys():
		var d := k - _focus_chunk
		if absi(d.x) > _view + 1 or absi(d.z) > _view + 1 or absi(d.y) > vy + 1:
			chunks[k].node.queue_free()
			chunks.erase(k)
		else:
			_update_collision(chunks[k])


func _pump_jobs() -> void:
	for k: Vector3i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[k]):
			WorkerThreadPool.wait_for_task_completion(_tasks[k])
			_tasks.erase(k)
	while _tasks.size() < MAX_JOBS and not _queue.is_empty():
		var k: Vector3i = _queue.pop_back()
		if not _tasks.has(k):
			_start(k, false)
	stats.jobs = _tasks.size()


func _start(k: Vector3i, urgent: bool) -> void:
	_pending[k] = true
	var job := Job.new()
	job.key = k
	job.version = _versions.get(k, 0)
	var digs: Array = _digs.get(k, []).duplicate()
	_tasks[k] = WorkerThreadPool.add_task(_work.bind(job, digs), urgent, "chunk")


## Thread : ne touche qu'à `layout` (lecture seule) et à son propre `job`.
func _work(job: Job, digs: Array) -> void:
	var t := Time.get_ticks_usec()
	job.density = layout.density_block(job.key, layout.make_noise(), digs)
	var m := ChunkMesher.build(job.density)
	job.conn = ChunkMesher.connectivity(job.density)
	if not m.indices.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m.verts
		arr[Mesh.ARRAY_NORMAL] = m.normals
		arr[Mesh.ARRAY_COLOR] = m.colors
		arr[Mesh.ARRAY_INDEX] = m.indices
		job.mesh = ArrayMesh.new()
		job.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		job.faces = m.faces
		job.decor = CaveDecor.scatter(layout, job.key, m, _decor_scale, digs)
	job.gen_us = Time.get_ticks_usec() - t
	_mutex.lock()
	_done.append(job)
	_mutex.unlock()


func _apply_done() -> void:
	var t := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t < APPLY_BUDGET_US:
		_mutex.lock()
		var job: Job = _done.pop_front() if not _done.is_empty() else null
		_mutex.unlock()
		if job == null:
			break
		_pending.erase(job.key)
		if job.version != _versions.get(job.key, 0):
			# Creusé pendant le calcul : résultat périmé.
			_queue.append(job.key)
			continue
		_apply(job)
	if not _announced and _queue.is_empty() and _pending.is_empty():
		_announced = true
		ready_around.emit()


func _apply(job: Job) -> void:
	var ch: Chunk = chunks.get(job.key)
	if ch == null:
		ch = Chunk.new()
		ch.key = job.key
		ch.node = Node3D.new()
		ch.node.position = Vector3(job.key) * CaveLayout.CHUNK
		ch.node.visible = false
		add_child(ch.node)
		ch.mesh = MeshInstance3D.new()
		ch.mesh.material_override = material
		ch.mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ch.node.add_child(ch.mesh)
		chunks[job.key] = ch
	ch.density = job.density
	ch.conn = job.conn
	ch.faces = job.faces
	ch.version += 1
	ch.mesh.mesh = job.mesh
	for d in ch.decor:
		d.queue_free()
	ch.decor.clear()
	for mesh: Mesh in job.decor:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = job.decor[mesh]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 26.0
		mmi.visibility_range_end_margin = 3.0
		ch.node.add_child(mmi)
		ch.decor.append(mmi)
	_update_collision(ch, true)
	stats.gen_us = lerpf(stats.gen_us, job.gen_us, 0.1) if stats.gen_us else job.gen_us
	stats.applied += 1
	_vis_dirty = true


func _update_collision(ch: Chunk, rebuild := false) -> void:
	var d := ch.key - _focus_chunk
	var near := maxi(absi(d.x), maxi(absi(d.y), absi(d.z))) <= COLLIDE_RANGE and not ch.faces.is_empty()
	if ch.body and (rebuild or not near):
		ch.body.queue_free()
		ch.body = null
	if near and ch.body == null:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(ch.faces)
		var col := CollisionShape3D.new()
		col.shape = shape
		ch.body = StaticBody3D.new()
		ch.body.collision_layer = 1
		ch.body.collision_mask = 0
		ch.body.add_to_group("roche")
		ch.body.add_child(col)
		ch.node.add_child(ch.body)


## Parcours du graphe des chunks depuis la caméra, sans jamais revenir en arrière.
func _update_visibility() -> void:
	var seen := {_focus_chunk: true}
	var queue: Array = [[_focus_chunk, -1, 0]]
	var head := 0
	while head < queue.size():
		var e: Array = queue[head]
		head += 1
		var k: Vector3i = e[0]
		var ch: Chunk = chunks.get(k)
		if ch == null:
			continue
		var exits := 63 if e[1] < 0 else int(ch.conn[e[1]])
		for f in 6:
			if exits & (1 << f) == 0 or e[2] & (1 << (f ^ 1)):
				continue
			var n := k + ChunkMesher.DIRS[f]
			if not seen.has(n):
				seen[n] = true
				queue.append([n, f ^ 1, e[2] | (1 << f)])
	var shown := 0
	for k: Vector3i in chunks:
		var v := seen.has(k)
		chunks[k].node.visible = v
		if v and chunks[k].mesh.mesh:
			shown += 1
	stats.visible = shown
	stats.loaded = chunks.size()


func is_seen(p: Vector3) -> bool:
	var ch: Chunk = chunks.get(CaveLayout.chunk_of(p))
	return ch != null and ch.node.visible


func is_loaded(p: Vector3) -> bool:
	var ch: Chunk = chunks.get(CaveLayout.chunk_of(p))
	return ch != null and (ch.body != null or ch.faces.is_empty())


## Creuse une sphère. Seuls les chunks touchés sont recalculés.
func dig(p: Vector3, r: float) -> void:
	var lo := CaveLayout.chunk_of(p - Vector3.ONE * (r + 1.5))
	var hi := CaveLayout.chunk_of(p + Vector3.ONE * (r + 1.5))
	for z in range(lo.z, hi.z + 1):
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var k := Vector3i(x, y, z)
				if not _digs.has(k):
					_digs[k] = []
				_digs[k].append(Vector4(p.x, p.y, p.z, r))
				_versions[k] = _versions.get(k, 0) + 1
				if not layout.by_chunk.has(k):
					layout.by_chunk[k] = PackedInt32Array()
				if _tasks.has(k) or _pending.has(k):
					continue
				_start(k, true)


func _update_flow(delta: float) -> void:
	if _flow_task >= 0:
		if WorkerThreadPool.is_task_completed(_flow_task):
			WorkerThreadPool.wait_for_task_completion(_flow_task)
			_flow_task = -1
			flow = _flow_next
		return
	_flow_cd -= delta
	var cell := FlowField.cell_of(focus)
	if _flow_cd > 0.0 or cell == _flow_cell:
		return
	_flow_cd = 0.3
	_flow_cell = cell
	var snap := {}
	for k: Vector3i in chunks:
		var d := k - _focus_chunk
		if absi(d.x) <= 2 and absi(d.y) <= 1 and absi(d.z) <= 2:
			snap[k] = chunks[k].density
	var from := focus
	_flow_task = WorkerThreadPool.add_task(func() -> void: _flow_next = FlowField.compute(snap, from), false, "flow")
